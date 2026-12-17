#!/usr/bin/env bash
set -euo pipefail

PROJECT_ID="${GCP_PROJECT_ID:-kachava-lux-guest-experience}"
REGION="${GCP_REGION:-us-central1}"
AR_REPO="${AR_REPO:-cloud-run-source-deploy}"
SERVICE_NAME="${SERVICE_NAME:-kachava-backend}"
GUEST_PORTAL_URL="${GUEST_PORTAL_URL:-https://kachava-lux-guest-experience.web.app}"
# How often Cloud Scheduler calls POST /api/v1/internal/pms/sync (job kachava-pms-sync, hourly).
PMS_SCHEDULER_EVERY_MINUTES="${PMS_SCHEDULER_EVERY_MINUTES:-60}"
# Test sender for the welcome email (a Gmail account and the only addresses it may write to); empty = off.
TEST_MAIL_USER="${TEST_MAIL_USER:-}"
TEST_MAIL_RECIPIENTS="${TEST_MAIL_RECIPIENTS:-}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# The backend refuses to start in production without these (see kachava-backend/src/main.ts).
: "${ADMIN_SERVICE_EMAIL:?Set ADMIN_SERVICE_EMAIL to the same value as ADMIN_STAFF_EMAIL in kachava-admin/config/prod.json}"
for SECRET in kachava-staff-jwt-secret kachava-realtime-admin-channel; do
  gcloud secrets describe "${SECRET}" --project="${PROJECT_ID}" >/dev/null || {
    echo "ERROR: secret ${SECRET} is missing in ${PROJECT_ID}." >&2
    exit 1
  }
done

# Optional secrets (Cloudbeds sync, guest email): mounted only when present, so the backend still deploys.
PMS_SECRETS=""
for PAIR in CLOUDBEDS_API_KEY=kachava-cloudbeds-api-key PMS_SYNC_TOKEN=kachava-pms-sync-token \
  GRAPH_MAIL_CLIENT_SECRET=kachava-graph-mail-secret TEST_MAIL_PASSWORD=kachava-test-mail-secret; do
  if gcloud secrets describe "${PAIR#*=}" --project="${PROJECT_ID}" >/dev/null 2>&1; then
    PMS_SECRETS="${PMS_SECRETS},${PAIR}:latest"
  else
    echo "WARN: secret ${PAIR#*=} not found; ${PAIR%%=*} stays unset (that integration is disabled)." >&2
  fi
done

echo "==> [1/4] Enabling required Google Cloud APIs & IAM permissions on project ${PROJECT_ID}..."
gcloud services enable \
  run.googleapis.com \
  cloudbuild.googleapis.com \
  artifactregistry.googleapis.com \
  --project="${PROJECT_ID}"

PROJECT_NUMBER="$(gcloud projects describe "${PROJECT_ID}" --format='value(projectNumber)')"
for SA in "${PROJECT_NUMBER}@cloudbuild.gserviceaccount.com" "${PROJECT_NUMBER}-compute@developer.gserviceaccount.com"; do
  gcloud projects add-iam-policy-binding "${PROJECT_ID}" --member="serviceAccount:${SA}" --role="roles/run.admin" --quiet >/dev/null 2>&1 || true
  gcloud projects add-iam-policy-binding "${PROJECT_ID}" --member="serviceAccount:${SA}" --role="roles/iam.serviceAccountUser" --quiet >/dev/null 2>&1 || true
done
# The Cloud Run runtime account must read the optional secrets it mounts.
for SECRET in kachava-cloudbeds-api-key kachava-pms-sync-token kachava-graph-mail-secret kachava-test-mail-secret; do
  if [[ "${PMS_SECRETS}" == *"${SECRET}"* ]]; then
    gcloud secrets add-iam-policy-binding "${SECRET}" --project="${PROJECT_ID}" --condition=None --quiet \
      --member="serviceAccount:${PROJECT_NUMBER}-compute@developer.gserviceaccount.com" \
      --role="roles/secretmanager.secretAccessor" >/dev/null
  fi
done

echo "==> [2/4] Ensuring Artifact Registry repository '${AR_REPO}' exists in ${REGION}..."
if ! gcloud artifacts repositories describe "${AR_REPO}" \
  --location="${REGION}" \
  --project="${PROJECT_ID}" >/dev/null 2>&1; then
  gcloud artifacts repositories create "${AR_REPO}" \
    --repository-format=docker \
    --location="${REGION}" \
    --description="Docker repository for Kachava Cloud Run services" \
    --project="${PROJECT_ID}"
fi

echo "==> [3/4] Submitting Cloud Build to build & deploy ${SERVICE_NAME}..."
cd "${REPO_ROOT}"
gcloud builds submit \
  --config=deploy/cloudbuild.yaml \
  --substitutions="^;^_ADMIN_SERVICE_EMAIL=${ADMIN_SERVICE_EMAIL};_PMS_SECRETS=${PMS_SECRETS};_PMS_SCHEDULER_EVERY_MINUTES=${PMS_SCHEDULER_EVERY_MINUTES};_TEST_MAIL_USER=${TEST_MAIL_USER};_TEST_MAIL_RECIPIENTS=${TEST_MAIL_RECIPIENTS}" \
  --project="${PROJECT_ID}" \
  .

echo "==> [4/4] Resolving deployed Cloud Run URL & updating web/admin prod.json..."
CLOUD_RUN_URL="$(gcloud run services describe "${SERVICE_NAME}" \
  --region="${REGION}" \
  --project="${PROJECT_ID}" \
  --format='value(status.url)')"

if [[ -z "${CLOUD_RUN_URL}" ]]; then
  echo "ERROR: Could not retrieve Cloud Run service URL for ${SERVICE_NAME}." >&2
  exit 1
fi

API_BASE_URL="${CLOUD_RUN_URL%/}/api/v1"

# Only API_BASE_URL changes: the Firebase web config in prod.json must survive.
API_BASE_URL="${API_BASE_URL}" node -e '
  const fs = require("fs");
  for (const file of process.argv.slice(1)) {
    const config = JSON.parse(fs.readFileSync(file, "utf8"));
    config.API_BASE_URL = process.env.API_BASE_URL;
    fs.writeFileSync(file, JSON.stringify(config, null, 2) + "\n");
  }
' "${REPO_ROOT}/kachava-web/config/prod.json" "${REPO_ROOT}/kachava-admin/config/prod.json"

echo "Backend deployed at: ${CLOUD_RUN_URL}"
echo "Updated kachava-web/config/prod.json and kachava-admin/config/prod.json with API_BASE_URL=${API_BASE_URL}"
