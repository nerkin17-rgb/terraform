variable "project_id" {
  type        = string
  description = "The GCP Project ID "

  validation {
    condition     = length(var.project_id) > 0
    error_message = "project_id must not be empty."
  }
}

variable "region" {
  type        = string
  default     = "europe-west1"
  description = "The target region"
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
  description = "The Secret Manager Tomorrow.io API key"

  validation {
    condition     = length(var.secret_id) > 0
    error_message = "secret_id must not be empty."
  }
}

variable "manage_secret" {
  type        = bool
  default     = true
}

variable "weather_location" {
  type        = string
  description = "The location to fetch weather for"

  validation {
    condition     = length(var.weather_location) > 0
    error_message = "weather_location must not be empty."
  }
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Extra labels"
}
