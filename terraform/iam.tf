# All IAM bindings live here, grouped by service account, so the
# least-privilege footprint of each SA can be reviewed in one place.

# --- function_sa: only what the ingestion function needs -------------------
resource "google_storage_bucket_iam_member" "cf_gcs_writer" {
  bucket = google_storage_bucket.weather_bucket.name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.function_sa.email}"
}

resource "google_secret_manager_secret_iam_member" "cf_secret_accessor" {
  secret_id = local.secret_id_resolved
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.function_sa.email}"
}

# --- airflow_sa: read bronze/write silver + load into BigQuery -------------
resource "google_storage_bucket_iam_member" "airflow_gcs_viewer" {
  bucket = google_storage_bucket.weather_bucket.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.airflow_sa.email}"
}

resource "google_storage_bucket_iam_member" "airflow_gcs_writer" {
  bucket = google_storage_bucket.weather_bucket.name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.airflow_sa.email}"
}

resource "google_bigquery_dataset_iam_member" "airflow_bq_editor" {
  dataset_id = google_bigquery_dataset.weather_dataset.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:${google_service_account.airflow_sa.email}"
}

resource "google_project_iam_member" "airflow_bq_job_user" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.airflow_sa.email}"
}

# --- scheduler_sa: only invoke the one Cloud Run service --------------------
resource "google_cloud_run_service_iam_member" "scheduler_invoker" {
  location = google_cloudfunctions2_function.weather_ingest.location
  service  = google_cloudfunctions2_function.weather_ingest.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.scheduler_sa.email}"
}
