resource "google_cloud_scheduler_job" "weather_trigger" {
  name             = "${var.env}-weather-ingest-every-10-min"
  description      = "Triggers weather ingestion every 10 minutes"
  schedule         = "*/10 * * * *"
  time_zone        = "UTC"
  attempt_deadline = "320s"
  depends_on       = [google_project_service.enable_apis]

  http_target {
    http_method = "POST"
    uri         = google_cloudfunctions2_function.weather_ingest.service_config[0].uri

    oidc_token {
      service_account_email = google_service_account.scheduler_sa.email
    }
  }
}
