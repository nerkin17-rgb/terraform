# Bronze/silver data lake bucket (medallion layers live under prefixes:
# bronze/... and silver/... inside the same bucket).
resource "google_storage_bucket" "weather_bucket" {
  name                        = "${var.project_id}-${var.env}-weather-data"
  location                    = var.region
  uniform_bucket_level_access = true
  force_destroy               = false # avoid accidental data loss on destroy
  labels                      = local.common_labels
}

# Separate bucket for Cloud Function deployment artifacts, kept apart from
# the data bucket so IAM/lifecycle policies can differ cleanly.
resource "google_storage_bucket" "source_bucket" {
  name                        = "${var.project_id}-${var.env}-cf-source"
  location                    = var.region
  uniform_bucket_level_access = true
  labels                      = local.common_labels
}

data "archive_file" "function_zip" {
  type        = "zip"
  source_dir  = "${path.module}/../cloud_function"
  output_path = "${path.module}/files/function.zip"
}

resource "google_storage_bucket_object" "zip" {
  name   = "source-${data.archive_file.function_zip.output_md5}.zip"
  bucket = google_storage_bucket.source_bucket.name
  source = data.archive_file.function_zip.output_path
}
