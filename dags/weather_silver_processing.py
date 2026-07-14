import json
import logging
import pandas as pd
from datetime import datetime, timedelta, timezone
from airflow import DAG
from airflow.decorators import task
from airflow.providers.google.cloud.transfers.gcs_to_bigquery import GCSToBigQueryOperator
from airflow.models.param import Param
from airflow.models import Variable
from google.cloud import storage

PROJECT_ID = Variable.get("gcp_project_id")
BUCKET_NAME = Variable.get("weather_bucket_name")
DATASET_NAME = Variable.get("bq_dataset_name")
TABLE_NAME = Variable.get("bq_gold_table_name")
LOCATION = Variable.get("weather_location")


required_vars = [PROJECT_ID, BUCKET_NAME, DATASET_NAME, TABLE_NAME, LOCATION]
if not all(required_vars):
    raise ValueError("Airflow Variables are missing")

default_args = {
    'owner': 'airflow',
    'start_date': datetime(2026, 1, 1),
    'retries': 1,
    'retry_delay': timedelta(minutes=5),
}

BQ_SCHEMA = [
    {"name": "source_object", "type": "STRING", "mode": "REQUIRED"},
    {"name": "event_time", "type": "TIMESTAMP", "mode": "REQUIRED"},
    {"name": "location_name", "type": "STRING", "mode": "REQUIRED"},
    {"name": "location_lat", "type": "FLOAT", "mode": "NULLABLE"},
    {"name": "location_lon", "type": "FLOAT", "mode": "NULLABLE"},
    {"name": "location_type", "type": "STRING", "mode": "NULLABLE"},
    {"name": "ingested_at_utc", "type": "TIMESTAMP", "mode": "REQUIRED"},
    {"name": "weather_temperature", "type": "FLOAT", "mode": "NULLABLE"},
    {"name": "weather_humidity", "type": "FLOAT", "mode": "NULLABLE"},
    {"name": "weather_windSpeed", "type": "FLOAT", "mode": "NULLABLE"},
    {"name": "weather_cloudCover", "type": "FLOAT", "mode": "NULLABLE"},
    {"name": "weather_precipitationProbability", "type": "FLOAT", "mode": "NULLABLE"},
]

def validate_record(record):
    data = record.get('data')
    location = record.get('location')
    if not isinstance(data, dict) or not isinstance(location, dict):
        return False, None

    values = data.get('values')
    if not isinstance(values, dict):
        return False, None

    event_time = data.get('time')
    location_name = location.get('name')
    if not event_time or not location_name:
        return False, None

    def check_float(val, min_val=None, max_val=None):
        if val is None:
            return None
        try:
            fval = float(val)
        except (ValueError, TypeError):
            return None
        if min_val is not None and (fval < min_val or fval > max_val):
            return None
        return fval

    temp = check_float(values.get('temperature'), -90, 70)
    hum = check_float(values.get('humidity'), 0, 100)
    wind = check_float(values.get('windSpeed'), 0, 150)
    cloud = check_float(values.get('cloudCover'), 0, 100)
    precip = check_float(values.get('precipitationProbability'), 0, 100)

    fields = {
        'temperature': temp,
        'humidity': hum,
        'windSpeed': wind,
        'cloudCover': cloud,
        'precipitationProbability': precip,
    }
    for field, validated in fields.items():
        original = values.get(field)
        if original is not None and validated is None:
            return False, None

    transformed = {
        "source_object": record.get('source_object', 'unknown'),
        "event_time": event_time,
        "location_name": location_name,
        "location_lat": location.get('lat'),
        "location_lon": location.get('lon'),
        "location_type": location.get('type'),
        "ingested_at_utc": datetime.now(timezone.utc).isoformat(),
        "weather_temperature": temp,
        "weather_humidity": hum,
        "weather_windSpeed": wind,
        "weather_cloudCover": cloud,
        "weather_precipitationProbability": precip,
    }
    return True, transformed

@task
def process_bronze_to_silver(**context):
    storage_client = storage.Client(project=PROJECT_ID)
    bucket = storage_client.bucket(BUCKET_NAME)

    params = context['params']
    if params.get('source_path'):
        prefix = params['source_path'].strip("/")
        target_time = context['logical_date'] - timedelta(hours=1)
    else:
        logical_date = context['logical_date']
        target_time = logical_date - timedelta(hours=1)
        prefix = f"bronze/weather/realtime/{LOCATION}/{target_time.strftime('%Y/%m/%d/%H')}"

    logging.info(f"Scanning GCS: gs://{BUCKET_NAME}/{prefix}")
    blobs = list(bucket.list_blobs(prefix=prefix))
    if not blobs:
        raise ValueError(f"No files found: {prefix}")

    valid_records = []
    invalid_count = 0
    for blob in blobs:
        if not blob.name.endswith('.json'):
            continue
        try:
            payload = json.loads(blob.download_as_bytes().decode('utf-8'))
        except json.JSONDecodeError:
            logging.warning(f"Invalid JSON in {blob.name}")
            invalid_count += 1
            continue

        payload['source_object'] = blob.name
        is_valid, transformed = validate_record(payload)
        if is_valid:
            valid_records.append(transformed)
        else:
            logging.warning(f"Record from {blob.name} failed validation")
            invalid_count += 1

    logging.info(f"Processed {len(blobs)} blobs, {len(valid_records)} valid, {invalid_count} invalid")

    if not valid_records:
        raise ValueError("No valid records")

    df = pd.DataFrame(valid_records)
    df.drop_duplicates(subset=['location_name', 'event_time'], keep='last', inplace=True)
    if df.empty:
        raise ValueError("Empty dataset")

    run_ts = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    silver_prefix = f"silver/weather/realtime/{LOCATION}/{target_time.strftime('%Y/%m/%d/%H')}"
    silver_blob = f"{silver_prefix}/{run_ts}_processed.csv"

    output_blob = bucket.blob(silver_blob)
    output_blob.upload_from_string(df.to_csv(index=False), content_type="text/csv")
    logging.info(f"Uploaded silver CSV://{BUCKET_NAME}/{silver_blob}")
    return silver_blob

with DAG(
    dag_id='weather_silver_processing',
    default_args=default_args,
    schedule_interval=None,
    catchup=False,
    params={
        "source_path": Param(None, type=["string", "null"], description="Override GCS prefix")
    },
    render_template_as_native_obj=True
) as dag:

    silver_file = process_bronze_to_silver()

    load_to_bq = GCSToBigQueryOperator(
        task_id='load_silver_to_bq_gold',
        bucket=BUCKET_NAME,
        source_objects=["{{ task_instance.xcom_pull(task_ids='process_bronze_to_silver') }}"],
        destination_project_dataset_table=f"{PROJECT_ID}.{DATASET_NAME}.{TABLE_NAME}",
        source_format='CSV',
        skip_leading_rows=1,
        write_disposition='WRITE_APPEND',
        schema_fields=BQ_SCHEMA,
        schema_update_options=['ALLOW_FIELD_RELAXATION'],
        project_id=PROJECT_ID,
    )

    silver_file >> load_to_bq