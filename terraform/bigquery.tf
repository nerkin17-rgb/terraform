resource "google_bigquery_dataset" "weather_dataset" {
  dataset_id = "weather_${var.env}"
  location   = var.region
  labels     = local.common_labels
  depends_on = [google_project_service.enable_apis]
}

resource "google_bigquery_table" "gold_weather" {
  dataset_id          = google_bigquery_dataset.weather_dataset.dataset_id
  table_id            = "gold_realtime_weather"
  deletion_protection = false

  time_partitioning {
    type  = "DAY"
    field = "event_time"
  }

  schema = <<EOF
[
  {"name": "source_object", "type": "STRING", "mode": "REQUIRED"},
  {"name": "event_time", "type": "TIMESTAMP", "mode": "REQUIRED"},
  {"name": "location_name", "type": "STRING", "mode": "REQUIRED"},
  {"name": "location_lat", "type": "FLOAT", "mode": "NULLABLE"},
  {"name": "location_lon", "type": "FLOAT", "mode": "NULLABLE"},
  {"name": "location_type", "type": "STRING", "mode": "NULLABLE"},
  {"name": "ingested_at_utc", "type": "TIMESTAMP", "mode": "REQUIRED"},
  {"name": "weather_temperature", "type": "FLOAT", "mode": "NULLABLE"},
  {"name": "weather_humidity", "type": "FLOAT", "mode": "NULLABLE"},
  {"name": "weather_windSpeed", "type": "FLOAT", "mode": "NULLABLE"},
  {"name": "weather_cloudCover", "type": "FLOAT", "mode": "NULLABLE"},
  {"name": "weather_precipitationProbability", "type": "FLOAT", "mode": "NULLABLE"}
]
EOF

  depends_on = [google_project_service.enable_apis]
}
