# GCP End-to-End Weather Data Platform

An end-to-end, serverless data platform on GCP following a Medallion Architecture (Bronze -> Silver -> Gold). Provisions infrastructure via Terraform, ingests raw API data via Cloud Functions Gen2, transforms and validates payloads via a local Airflow DAG, and loads structured records into BigQuery.

---

## 🏗️ Architecture & Data Flow

```
[ Tomorrow.io API ]
        │
        ▼ (Every 10 min)
┌─────────────────────────────────────────────────────────────┐
│ Bronze Layer (Cloud Function Gen2)                          │
│   └── Ingests raw JSON: `gs://<bucket>/bronze/...`          │
└──────────────────────────────┬──────────────────────────────┘
                               │
                               ▼ (Hourly)
┌─────────────────────────────────────────────────────────────┐
│ Silver Layer (Local Airflow DAG: weather_silver_processing) │
│   ├─ Validates structure & numerical value ranges           │
│   ├─ Deduplicates records on (location_name, event_time)    │
│   └── Writes CSV output: `gs://<bucket>/silver/...`         │
└──────────────────────────────┬──────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────┐
│ Gold Layer (BigQuery Serving)                               │
│   └── Appends records into `weather_gold.realtime`          │
└──────────────────────────────┴──────────────────────────────┘
```

---

## 🚀 Deployment & Infrastructure (Terraform)

Infrastructure is managed via Terraform under `terraform/` using least-privilege IAM:

* **Resources**: GCS Bucket, Cloud Function Gen2 (Cloud Run backend), Secret Manager (API Keys), BigQuery Dataset & Table.
* **Security**: Dedicated service accounts for Ingestion, Airflow, and BigQuery loading.

```bash
cd terraform
terraform init
terraform apply
```

---

## 🔄 Airflow Processing & Validation

The DAG `weather_silver_processing` executes hourly (or manually with `source_path` parameter):

1. **Validation Rules**: Drops records failing schema checks or range limits (`temperature` -90..70°C, `humidity`/`cloudCover`/`precipitationProbability` 0..100%, `windSpeed` 0..150).
2. **Deduplication**: Removes duplicates by composite key `(location_name, event_time)`.
3. **BigQuery Load**: Writes clean CSV to Silver GCS and loads records into BigQuery using `GCSToBigQueryOperator`.
