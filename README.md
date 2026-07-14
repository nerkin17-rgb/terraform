# weather-pipeline infra

## Structure

```
.
├── .env.example              # copy to .env, fill in, never commit .env itself
├── terraform/
│   ├── versions.tf           # terraform + provider version pins, backend stub
│   ├── provider.tf           # google provider config
│   ├── variables.tf          # input variables + validation
│   ├── locals.tf             # shared labels/naming, secret_id resolution
│   ├── apis.tf                # google_project_service
│   ├── service_accounts.tf   # one SA per service
│   ├── storage.tf            # GCS buckets + function source packaging
│   ├── secret_manager.tf     # secret CONTAINER only, never the value
│   ├── bigquery.tf           # dataset + gold table
│   ├── cloud_function.tf     # Gen2 ingestion function
│   ├── scheduler.tf          # 10-minute trigger
│   ├── iam.tf                # all IAM bindings, grouped by service account
│   ├── outputs.tf
│   └── environments/
│       ├── dev.tfvars        # non-sensitive per-env config, tracked in git
│       └── prod.tfvars
├── scripts/
│   ├── deploy.sh              # reads .env -> picks env -> runs terraform
│   └── set-secret.sh          # pushes the API key into Secret Manager
├── cloud_function/
├── dags/
└── docker-compose.yml
```

## Why split like this

Each file groups one kind of resource (service accounts, storage, IAM, ...)
instead of one 190-line `main.tf`. This makes diffs in code review small and
scoped, and makes the least-privilege IAM footprint of each service account
reviewable in one place (`iam.tf`).

## Switching between dev and prod

Terraform itself doesn't read `.env` files - `scripts/deploy.sh` does, and
translates that into the right `-var-file` and remote state prefix:

```bash
cp .env.example .env
# edit .env: set ENV=dev (or prod), TF_STATE_BUCKET, GCP_PROJECT_ID

scripts/deploy.sh plan
scripts/deploy.sh apply
```

To switch environments, just change `ENV=` in `.env` - no code changes,
no manual `-var-file` flags to remember, and no risk of applying dev config
against the prod project.

`terraform/environments/dev.tfvars` and `prod.tfvars` only ever contain
non-sensitive config (project id, region, location, secret *name*) so they
are safe to commit.

## Secrets

Terraform provisions the Secret Manager secret **container** only
(`secret_manager.tf`). The actual API key value is never written to a `.tf`
file or `.tfvars` file, so it never appears in `terraform plan` output or in
state history that gets reviewed. After `terraform apply`:

```bash
# TOMORROW_API_KEY must be set in your shell or .env, never committed
scripts/set-secret.sh
```

## First-time state bucket

`versions.tf` declares an empty `backend "gcs" {}` block; the actual bucket
and prefix are supplied at `terraform init` time by `scripts/deploy.sh` via
`-backend-config`. Create the state bucket once by hand (or with a tiny
separate bootstrap stack) before the first `deploy.sh` run.
