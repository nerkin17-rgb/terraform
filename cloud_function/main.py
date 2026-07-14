import os
import requests
import functions_framework
from datetime import datetime, timezone
from google.cloud import storage

storage_client = storage.Client()

@functions_framework.http
def fetch_weather(request):
    api_key = os.environ.get("TOMORROW_API_KEY")
    bucket_name = os.environ.get("GCS_BUCKET")
    location = os.environ.get("WEATHER_LOCATION")

    if not api_key:
        return "Missing TOMORROW_API_KEY", 500
    if not bucket_name:
        return "Missing GCS_BUCKET", 500
    if not location:
        return "Missing WEATHER_LOCATION", 500

    url = f"https://api.tomorrow.io/v4/weather/realtime?location={location}&apikey={api_key}"
    headers = {"accept": "application/json"}

    try:
        response = requests.get(url, headers=headers, timeout=10)
        response.raise_for_status()
    except requests.RequestException as e:
        print(f"Error fetching data from API: {e}")
        return f"API Error: {e}", 502

    now = datetime.now(timezone.utc)
    date_path = now.strftime("%Y/%m/%d/%H")
    timestamp_str = now.strftime("%Y%m%dT%H%M%SZ")
    blob_name = f"bronze/weather/realtime/{location}/{date_path}/{timestamp_str}.json"

    try:
        bucket = storage_client.bucket(bucket_name)
        blob = bucket.blob(blob_name)
        blob.upload_from_string(
            data=response.text,   # используем исходный текст ответа
            content_type="application/json"
        )
        print(f"Successfully saved raw record://{bucket_name}/{blob_name}")
        return "OK", 200
    except Exception as e:
        print(f"GCS Upload Error: {e}")
        return f"Storage Error: {e}", 500