variable "project_id" {
  type        = string
  description = "The GCP Project ID where resources will be deployed"
}

variable "region" {
  type        = string
  default     = "europe-west1"
  description = "The target GCP region for regional resources"
}

variable "env" {
  type        = string
  default     = "dev"
  description = "Deployment environment naming prefix (e.g. dev, prod)"
}

variable "secret_id" {
  type        = string
  description = "The ID of the Secret in Secret Manager containing Tomorrow.io API key"
}

variable "weather_location" {
  type        = string
  description = "The location to fetch weather for"
}