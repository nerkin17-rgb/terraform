resource "google_cloudfunctions2_function" "weather_ingest" {
  name        = "${var.env}-weather-ingest-realtime"
  location    = var.region
  description = "Ingests live weather data into the bronze GCS layer"
  labels      = local.common_labels
  depends_on  = [google_project_service.enable_apis]

  build_config {
    runtime     = "python310"
    entry_point = "fetch_weather"
    source {
      storage_source {
        bucket = google_storage_bucket.source_bucket.name
        object = google_storage_bucket_object.zip.name
      }
    }
  }

  service_config {
    max_instance_count    = 3
    min_instance_count    = 0
    available_memory      = "256M"
    timeout_seconds        = 60
    service_account_email = google_service_account.function_sa.email

    secret_environment_variables {
      key        = "TOMORROW_API_KEY"
      project_id = var.project_id
      secret     = local.secret_id_resolved
      version    = "latest"
    }

    environment_variables = {
      GCS_BUCKET       = google_storage_bucket.weather_bucket.name
      WEATHER_LOCATION = var.weather_location
    }
  }
}
