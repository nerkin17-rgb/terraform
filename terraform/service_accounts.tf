# One service account per service/actor - never a shared "do everything" SA.
# Each SA is granted only the roles it strictly needs in iam.tf.

resource "google_service_account" "function_sa" {
  account_id   = "${var.env}-weather-cf-sa"
  display_name = "Weather Cloud Function SA (${var.env})"
}

resource "google_service_account" "airflow_sa" {
  account_id   = "${var.env}-weather-airflow-sa"
  display_name = "Weather Airflow SA (${var.env})"
}

resource "google_service_account" "scheduler_sa" {
  account_id   = "${var.env}-weather-scheduler-sa"
  display_name = "Weather Scheduler SA (${var.env})"
}
