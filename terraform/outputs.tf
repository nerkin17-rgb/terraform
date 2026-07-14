output "cloud_function_url" {
  value = google_cloudfunctions2_function.weather_ingest.service_config[0].uri
}

output "airflow_sa_email" {
  value       = google_service_account.airflow_sa.email
}

output "bucket_name" {
  value       = google_storage_bucket.weather_bucket.name
}

output "bigquery_table" {
  value       = "${var.project_id}.${google_bigquery_dataset.weather_dataset.dataset_id}.${google_bigquery_table.gold_weather.table_id}"
}