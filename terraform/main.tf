resource "google_project_service" "enable_apis" {
  for_each = toset([
    "cloudfunctions.googleapis.com",
    "cloudscheduler.googleapis.com",
    "bigquery.googleapis.com",
    "storage.googleapis.com",
    "secretmanager.googleapis.com",
    "cloudbuild.googleapis.com",
    "run.googleapis.com",
  ])
  service = each.key
  disable_on_destroy = false
}

resource "google_service_account" "function_sa" {
  account_id = "${var.env}-weather-cf-sa"
  display_name = "Weather Cloud Function SA"
}

resource "google_service_account" "airflow_sa" {
  account_id = "${var.env}-weather-airflow-sa"
  display_name = "Weather Airflow SA"
}

resource "google_service_account" "scheduler_sa" {
  account_id = "${var.env}-weather-scheduler-sa"
  display_name = "Weather Scheduler SA"
}

resource "google_storage_bucket" "weather_bucket" {
  name = "${var.project_id}-${var.env}-weather-data"
  location = var.region
  uniform_bucket_level_access = true
  force_destroy = false
  labels = {
    environment = var.env
    owner = "data-team"
  }
}

resource "google_storage_bucket" "source_bucket" {
  name = "${var.project_id}-${var.env}-cf-source"
  location = var.region
  uniform_bucket_level_access = true
}

resource "google_storage_bucket_object" "zip" {
  name = "source-${data.archive_file.function_zip.output_md5}.zip"
  bucket = google_storage_bucket.source_bucket.name
  source = data.archive_file.function_zip.output_path
}

data "archive_file" "function_zip" {
  type = "zip"
  source_dir = "${path.module}/../cloud_function"
  output_path = "${path.module}/files/function.zip"
}

resource "google_bigquery_dataset" "weather_dataset" {
  dataset_id = "weather_${var.env}"
  location = var.region
  depends_on = [google_project_service.enable_apis]
}

resource "google_bigquery_table" "gold_weather" {
  dataset_id = google_bigquery_dataset.weather_dataset.dataset_id
  table_id = "gold_realtime_weather"
  deletion_protection = false
  time_partitioning {
    type = "DAY"
    field = "event_time"
  }
  schema = <<EOF
[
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
  {"name": "weather_precipitationProbability", "type": "FLOAT", "mode": "NULLABLE"}
]
EOF
  depends_on = [google_project_service.enable_apis]
}

resource "google_cloudfunctions2_function" "weather_ingest" {
  name = "weather-ingest-realtime"
  location = var.region
  description = "Ingests live weather data"
  depends_on = [google_project_service.enable_apis]

  build_config {
    runtime = "python310"
    entry_point = "fetch_weather"
    source {
      storage_source {
        bucket = google_storage_bucket.source_bucket.name
        object = google_storage_bucket_object.zip.name
      }
    }
  }

  service_config {
    max_instance_count = 3
    min_instance_count = 0
    available_memory = "256M"
    timeout_seconds = 60
    service_account_email = google_service_account.function_sa.email

    secret_environment_variables {
      key = "TOMORROW_API_KEY"
      project_id = var.project_id
      secret = var.secret_id
      version = "latest"
    }

    environment_variables = {
      GCS_BUCKET = google_storage_bucket.weather_bucket.name
      WEATHER_LOCATION = var.weather_location
    }
  }
}

resource "google_storage_bucket_iam_member" "cf_gcs_writer" {
  bucket = google_storage_bucket.weather_bucket.name
  role = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.function_sa.email}"
}

resource "google_secret_manager_secret_iam_member" "cf_secret_accessor" {
  secret_id = var.secret_id
  role = "roles/secretmanager.secretAccessor"
  member = "serviceAccount:${google_service_account.function_sa.email}"
}

resource "google_storage_bucket_iam_member" "airflow_gcs_viewer" {
  bucket = google_storage_bucket.weather_bucket.name
  role = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.airflow_sa.email}"
}

resource "google_storage_bucket_iam_member" "airflow_gcs_writer" {
  bucket = google_storage_bucket.weather_bucket.name
  role = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.airflow_sa.email}"
}

resource "google_bigquery_dataset_iam_member" "airflow_bq_editor" {
  dataset_id = google_bigquery_dataset.weather_dataset.dataset_id
  role = "roles/bigquery.dataEditor"
  member = "serviceAccount:${google_service_account.airflow_sa.email}"
}

resource "google_project_iam_member" "airflow_bq_job_user" {
  project = var.project_id
  role = "roles/bigquery.jobUser"
  member = "serviceAccount:${google_service_account.airflow_sa.email}"
}

resource "google_cloud_run_service_iam_member" "scheduler_invoker" {
  location = google_cloudfunctions2_function.weather_ingest.location
  service = google_cloudfunctions2_function.weather_ingest.name
  role = "roles/run.invoker"
  member = "serviceAccount:${google_service_account.scheduler_sa.email}"
}

resource "google_cloud_scheduler_job" "weather_trigger" {
  name = "weather-ingest-every-10-min"
  description = "Triggers weather ingestion"
  schedule = "*/10 * * * *"
  time_zone = "UTC"
  attempt_deadline = "320s"
  depends_on = [google_project_service.enable_apis]

  http_target {
    http_method = "POST"
    uri = google_cloudfunctions2_function.weather_ingest.service_config[0].uri

    oidc_token {
      service_account_email = google_service_account.scheduler_sa.email
    }
  }
}