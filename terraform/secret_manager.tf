resource "google_secret_manager_secret" "weather_api_key" {
  count     = var.manage_secret ? 1 : 0
  secret_id = var.secret_id

  replication {
    auto {}
  }

  labels     = local.common_labels
  depends_on = [google_project_service.enable_apis]
}
