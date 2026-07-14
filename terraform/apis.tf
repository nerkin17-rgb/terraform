# Enables the GCP APIs the rest of this configuration depends on.
# `disable_on_destroy = false` avoids accidentally disabling shared project
# APIs when this stack is torn down (state-safe / non-destructive default).
resource "google_project_service" "enable_apis" {
  for_each = toset([
    "cloudfunctions.googleapis.com",
    "cloudscheduler.googleapis.com",
    "bigquery.googleapis.com",
    "storage.googleapis.com",
    "secretmanager.googleapis.com",
    "cloudbuild.googleapis.com",
    "run.googleapis.com",
  ])

  service            = each.key
  disable_on_destroy = false
}
