# IMPORTANT: this only manages the secret CONTAINER (metadata: id, replication,
# labels). The secret VALUE (Tomorrow.io API key) is intentionally never set
# here, so it never appears in .tf files, `terraform plan` output, or Terraform
# state history that gets reviewed/committed. Push the value with:
#   scripts/set-secret.sh
# after `terraform apply` has created the secret.

resource "google_secret_manager_secret" "weather_api_key" {
  count     = var.manage_secret ? 1 : 0
  secret_id = var.secret_id

  replication {
    auto {}
  }

  labels     = local.common_labels
  depends_on = [google_project_service.enable_apis]
}
