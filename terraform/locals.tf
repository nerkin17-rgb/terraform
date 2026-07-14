locals {
  # Single source of truth for labels applied across resources.
  common_labels = merge(
    {
      environment = var.env
      owner       = "data-team"
      project     = "weather-pipeline"
    },
    var.labels
  )

  name_prefix = "${var.env}-weather"

  # Resolve which secret_id to reference depending on whether Terraform
  # created the secret container itself or it already existed.
  secret_id_resolved = var.manage_secret ? google_secret_manager_secret.weather_api_key[0].secret_id : var.secret_id
}
