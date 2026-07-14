#!/usr/bin/env bash
# Usage: scripts/deploy.sh [plan|apply|destroy]
#
# Reads ENV (dev|prod) and TF_STATE_BUCKET from .env, then runs terraform
# with the matching environments/$ENV.tfvars and a per-env state prefix.
# Terraform itself never reads .env - this script is the only place that does.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ -f "${ROOT_DIR}/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env"
  set +a
else
  echo "No .env found. Copy .env.example to .env first." >&2
  exit 1
fi

ENV="${ENV:-dev}"
if [[ "${ENV}" != "dev" && "${ENV}" != "prod" ]]; then
  echo "ENV must be 'dev' or 'prod' (got: '${ENV}')" >&2
  exit 1
fi

: "${TF_STATE_BUCKET:?Set TF_STATE_BUCKET in .env}"

ACTION="${1:-plan}"
VAR_FILE="environments/${ENV}.tfvars"

echo ">> environment: ${ENV}"
echo ">> action:      ${ACTION}"
echo ">> var-file:    ${VAR_FILE}"

cd "${ROOT_DIR}/terraform"

terraform init -reconfigure \
  -backend-config="bucket=${TF_STATE_BUCKET}" \
  -backend-config="prefix=weather-pipeline/${ENV}"

case "${ACTION}" in
  plan)
    terraform plan -var-file="${VAR_FILE}"
    ;;
  apply)
    terraform apply -var-file="${VAR_FILE}"
    ;;
  destroy)
    terraform destroy -var-file="${VAR_FILE}"
    ;;
  *)
    echo "Unknown action: ${ACTION} (expected plan|apply|destroy)" >&2
    exit 1
    ;;
esac
