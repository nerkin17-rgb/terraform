#!/usr/bin/env bash
# Usage: scripts/set-secret.sh [secret_id]
#
# Adds a new secret version with the Tomorrow.io API key. Run this once
# after `terraform apply` has created the secret container. The key value
# never passes through Terraform, so it never lands in .tf files, plan
# output, or state.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ -f "${ROOT_DIR}/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env"
  set +a
fi

: "${GCP_PROJECT_ID:?Set GCP_PROJECT_ID in .env or your shell}"
: "${TOMORROW_API_KEY:?Set TOMORROW_API_KEY in .env or your shell before running this}"

SECRET_ID="${1:-tomorrow-api-key}"

printf '%s' "${TOMORROW_API_KEY}" | gcloud secrets versions add "${SECRET_ID}" \
  --project="${GCP_PROJECT_ID}" \
  --data-file=-

echo "New secret version added to '${SECRET_ID}' in project '${GCP_PROJECT_ID}'."
