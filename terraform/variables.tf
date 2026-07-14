variable "project_id" {
  type        = string
  description = "The GCP Project ID where resources will be deployed"

  validation {
    condition     = length(var.project_id) > 0
    error_message = "project_id must not be empty."
  }
}

variable "region" {
  type        = string
  default     = "europe-west1"
  description = "The target GCP region for regional resources"
}

variable "env" {
  type        = string
  description = "Deployment environment. Controls naming and which .tfvars file is used."

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env must be one of: dev, prod."
  }
}

variable "secret_id" {
  type        = string
  description = "The Secret Manager secret ID that will hold the Tomorrow.io API key"

  validation {
    condition     = length(var.secret_id) > 0
    error_message = "secret_id must not be empty."
  }
}

variable "manage_secret" {
  type        = bool
  default     = true
  description = <<-EOT
    If true, Terraform creates the Secret Manager secret CONTAINER (metadata only).
    If false, Terraform assumes a secret with id `secret_id` already exists and
    only manages IAM access to it.
    In both cases the secret VALUE (the API key) is never set via Terraform -
    it is pushed separately with scripts/set-secret.sh so it never ends up in
    .tf files, plan output, or state history reviewed in code.
  EOT
}

variable "weather_location" {
  type        = string
  description = "The location to fetch weather for (e.g. 'Amsterdam')"

  validation {
    condition     = length(var.weather_location) > 0
    error_message = "weather_location must not be empty."
  }
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Extra labels merged into every resource that supports labels (in addition to env/owner)."
}
