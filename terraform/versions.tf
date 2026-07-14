terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.30"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }

  # Remote state is strongly recommended once you're past solo/dev use.
  # Kept commented so `terraform init` still works out of the box locally.
  # Bucket/prefix are supplied at init-time (see scripts/deploy.sh), so the
  # same code works for both dev and prod without editing this file.
  #
  # backend "gcs" {}
}
