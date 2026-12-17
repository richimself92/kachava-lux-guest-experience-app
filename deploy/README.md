# Kachava Luxury Guest Experience — GCP Cloud Run & Firebase Hosting Deployment

This directory contains the production deployment configuration for the `kachava-lux-guest-experience` Google Cloud & Firebase project, engineered for **ultra-low cost** (scale-to-zero when idle) and high concurrency.

---

## Architecture & Cost Profile

| Component | Target Resource | Configuration | Cost Optimization |
| :--- | :--- | :--- | :--- |
| **Backend API (`kachava-backend/`)** | Cloud Run (`kachava-backend`, `us-central1`) | `1 vCPU`, `512Mi RAM`, `concurrency=80` | `min-instances=0`, `max-instances=2`, `--cpu-throttling` (Request-based billing; $0 when idle) |
| **Database** | Cloud Firestore (`kavacha-db`) | Named database in `us-central1` | Automatic cold-start hydration on first request after scale-to-zero |
| **Object Storage** | Cloud Storage (`kachava-lux-store`) | Signed V4 PUT/GET URLs | Direct browser-to-GCS uploads |
| **Guest Portal (`kachava-web/`)** | Firebase Hosting (`kachava-lux-guest-experience`) | Static Flutter Web SPA (`kachava-web/build/web`) | Global CDN with immutable asset caching |
| **Admin Dashboard (`kachava-admin/`)** | Firebase Hosting (`kachava-lux-admin`) | Static Flutter Web SPA (`kachava-admin/build/web`) | Global CDN with immutable asset caching |

---

## Files in `deploy/`

- **`cloudbuild.yaml`**: Cloud Build pipeline that builds `kachava-backend/Dockerfile`, pushes the image to Artifact Registry (`us-central1-docker.pkg.dev/kachava-lux-guest-experience/cloud-run-source-deploy/kachava-backend`), and deploys `kachava-backend` to Cloud Run with `--min-instances=0`.
- **`cloudrun-service.yaml`**: Declarative Knative `serving.knative.dev/v1` Service manifest matching the Cloud Run runtime settings.
- **`deploy-backend.sh`**: Enables required GCP APIs, provisions the Artifact Registry repository if needed, triggers Cloud Build, resolves the live Cloud Run URL, and writes `"API_BASE_URL": "<CLOUD_RUN_URL>/api/v1"` into `kachava-web/config/prod.json` and `kachava-admin/config/prod.json`.
- **`deploy-hosting.sh`**: Ensures both Firebase Hosting sites (`kachava-lux-guest-experience` and `kachava-lux-admin`) exist, compiles both Flutter Web apps using `--dart-define-from-file=config/prod.json`, and deploys them to Firebase Hosting.
- **`deploy-all.sh`**: End-to-end orchestrator that runs `./deploy/deploy-backend.sh` followed by `./deploy/deploy-hosting.sh`.

---

## Usage

### 1. Deploy Everything (Backend + Both Portals)
```bash
./deploy/deploy-all.sh
```

### 2. Deploy Only the Backend (Cloud Build -> Cloud Run)
```bash
./deploy/deploy-backend.sh
```

### 3. Deploy Only the Frontends (Flutter Web -> Firebase Hosting)
```bash
./deploy/deploy-hosting.sh
```

## Cloudbeds sync scheduler
The backend gets `PMS_SCHEDULER_EVERY_MINUTES=60` (Settings shows it read-only as `pms.checkEveryMinutes`
and rejects shorter sync intervals). One Cloud Scheduler job triggers the sync every hour, so a paid booking reaches staff within 2 hours; the backend runs it
only when auto-sync is on and the interval has passed (5 min tolerance). Create it once (owner approval required):
```bash
gcloud scheduler jobs create http kachava-pms-sync \
  --project=kachava-lux-guest-experience --location=us-central1 \
  --schedule="0 * * * *" --time-zone="America/Cancun" \
  --http-method=POST --uri="<API>/api/v1/internal/pms/sync" \
  --headers="X-Sync-Token=$(gcloud secrets versions access latest --secret=kachava-pms-sync-token)"
```
`<API>` is the Cloud Run URL; the token comes from secret `kachava-pms-sync-token` (same value the service
mounts as `PMS_SYNC_TOKEN`).

Moving an existing daily job to hourly (owner approval): deploy the backend, run `gcloud scheduler jobs update http
kachava-pms-sync --location=us-central1 --schedule="0 * * * *"`, then choose "Every hour" in Settings › Cloudbeds. If the schedule changes, deploy with the matching `PMS_SCHEDULER_EVERY_MINUTES`.

## Staff sign-in with Microsoft (ADR-014)
One-time setup (owner):
1. **Microsoft Entra ID** › App registrations › New: "Kachava Command Center", *Accounts in this
   organizational directory only*. Redirect URI (Web):
   `https://kachava-lux-guest-experience.firebaseapp.com/__/auth/handler`. Create a client secret and
   note the **Application (client) ID** and the **Directory (tenant) ID**.
2. **Firebase console** › Authentication › Sign-in method › Microsoft: enable it with that client ID and
   secret. Settings › Authorized domains: add `kachava-lux-admin.web.app`.
3. **Command Center** › Settings › Staff: register every staff member with the email exactly as in
   Microsoft 365 and their role (at least one active HOST_ADMIN).

Rollout (each step with owner approval):
1. Deploy the backend from this feature: `POST /admin/auth/microsoft` is added, and the silent login is
   still on.
2. Set `kachava-admin/config/prod.json` `ADMIN_AUTH_MODE` to `"microsoft"` and `MICROSOFT_TENANT_ID` to the
   tenant id, and remove `ADMIN_STAFF_EMAIL`. Then deploy hosting and sign in with a registered account.
3. Turn the silent login off: add `ADMIN_SILENT_LOGIN=false` to the backend env vars
   (`deploy/cloudbuild.yaml` `--update-env-vars`) and deploy the backend. Check that
   `POST /admin/auth/login` answers 401.

## Inclusions by reservation source (ADR-015)
Each step needs the owner's approval. The migration is a dry run unless `--apply`.
1. Deploy the Firestore indexes first, then wait until Firebase shows them as built:
   `firebase deploy --only firestore:indexes`. This adds the `reservationSource` indexes behind
   `GET /admin/stays?source=`.
2. Deploy the backend, then hosting (both apps): `./deploy/deploy-all.sh`, or the two scripts.
3. Dry run against production. Review the report: each stay's source, the catalog changes, and which
   open stays gain or lose an inclusion.
   ```bash
   cd kachava-backend
   npm run migrate:reservation-sources -- --project <prod> --rebuild-entitlements
   ```
   Before it, in Settings › Cloudbeds › Marketing agencies, list the agency sources ("SAIL") so the
   next full sync (06:00) moves their stays to Marketing agency.
4. Apply the same command with `--apply --allow-production`. It is idempotent: a second dry run
   reports nothing left.
   - Departed stays keep their inclusions.
   - Open stays keep what they already used.
5. In the Command Center, filter Reservations by "Review source" and confirm those stays.

Local sample guest links, one per source (the local stack only; `--apply` creates them):
`cd kachava-backend && npm run sample:source-stays:local -- --apply`.

## Guest welcome email (ADR-016)
One-time setup (owner). Without it the backend runs and the Command Center shows the email as not configured.
1. Check that `reservations@kachavalux.com` is a mailbox someone reads, with the display name guests should
   see. Owner decision (2026-12-17): "Reservas Kachava Lux", the mailbox name; the backend sends the same name.
2. **Entra ID** › App registrations › New: "Kachava Guest Email", single tenant, separate from the staff
   sign-in app. Create a client secret.
3. **Exchange Online** › RBAC for Applications: give that app the role `Application Mail.Send` with a
   management scope holding only that mailbox. Do **not** also grant `Mail.Send` in Entra: it would let the
   app send as every mailbox.
4. **Microsoft Defender** › Email authentication › DKIM: enable it for `kachavalux.com` (two CNAME records).
5. Store the secret without showing it: `gcloud secrets create kachava-graph-mail-secret --data-file=-`.
6. Set `_GRAPH_MAIL_TENANT_ID` and `_GRAPH_MAIL_CLIENT_ID` in `deploy/cloudbuild.yaml`, then deploy.
7. Send to our own Gmail, Outlook and iPhone accounts; check SPF, DKIM and DMARC in the headers.

Entra secrets expire: note the date and renew it before then.

**Live test before Microsoft 365 is connected:** store a Gmail app password in `kachava-test-mail-secret` and deploy with
`TEST_MAIL_USER=<gmail account> TEST_MAIL_RECIPIENTS=<test addresses, comma separated> ./deploy/deploy-backend.sh`. While it
is on, every email leaves from that account marked `[TEST]`, and any address outside the list is refused. A deploy
without those variables turns it off; afterwards delete the secret and revoke the app password.

## Storage CORS
Admin photo uploads PUT directly to Cloud Storage with `Content-Type` and `x-goog-content-length-range`
(signed size limit), so both headers must be allowed. Apply after creating a bucket:
`gcloud storage buckets update gs://<bucket> --cors-file=deploy/storage-cors/<bucket>.json`
