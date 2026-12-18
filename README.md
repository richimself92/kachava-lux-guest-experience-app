# Kachava Lux — Guest Experience & Command Center

**Kachava Lux** is a boutique villa resort (8 villas, Riviera Maya). This monorepo holds its bilingual (EN / ES)
digital guest experience and the staff operations console:

- **Guest portal** (`kachava-web/`): each reservation gets a private magic link (`?guestId=<uuid>`, installable
  PWA). The guest is welcomed by first name, follows a numbered journey (before arrival · during the stay ·
  departure), books services, checks in digitally and messages the Resort Host.
- **Command Center** (`kachava-admin/`): the staff console for reservations, guests, villas, the service
  catalog, request queues, transport, tasks, alerts, settings and the Cloudbeds sync.
- **Backend** (`kachava-backend/`): one NestJS REST API (`/api/v1`) on Cloud Run; Firestore (`kavacha-db`) is the
  single source of truth and Cloud Storage (`kachava-lux-store`) keeps photos and passports behind signed URLs.

Agent rules and conventions: [`AGENTS.md`](AGENTS.md). UI/UX: [`DESIGN.md`](DESIGN.md) (owned by the client).
Feature docs and ADRs: [`doc/kachava-command-center/`](doc/kachava-command-center/) — start with
[`spec.md`](doc/kachava-command-center/spec.md) and [`guest-ux.md`](doc/kachava-command-center/guest-ux.md).

---

## Live environments (`kachava-lux-guest-experience`)

| Service | Platform | URL |
| :--- | :--- | :--- |
| Guest portal | Firebase Hosting | https://kachava-lux-guest-experience.web.app (needs a guest link) |
| Command Center | Firebase Hosting | https://kachava-lux-admin.web.app |
| Backend API | Cloud Run (`us-central1`) | https://kachava-backend-753252020365.us-central1.run.app/api/v1 |

---

## What the apps do today

### Guest portal (`kachava-web/`)
- **Home:** villa hero with "Welcome to Kachava Lux, {firstName}", a one-time welcome modal (story and
  service carousel, configured in Settings), stay dates and Wi-Fi, and the numbered journey. No step is locked
  by date; the date only decides which step opens first.
- **Expedite Villa Check-In** (any time before arrival): confirm the stay → one card per guest on the
  reservation (full name, nationality, date of birth, passport number and passport photo; **every guest is
  required**) → release waiver.
- **Services:** one catalog managed in the Command Center (dining, experiences, wellness, in-villa,
  transportation). Forms by type: orders, bookings, preferences and the transfer wizard.
  - **Transfers:** landing / flight / pickup times from lists; departures suggest the villa pickup from the
    airport (Cancún 5 h, Tulum 4 h before an international flight, 1 h less for domestic) and allow only
    earlier pickups; guest pickups 4:00 AM–10:00 PM; vehicles by party size (SUV 6, Toyota Hiace 10).
  - **Service questions:** a service may ask extra questions per booking or per guest (e.g. golf: handicap,
    club rental, right/left-handed, shaft, junior clubs; pillow menu: the bedroom). Options can limit their
    times (18 holes in the afternoon until 4:00 PM).
- **1.2 Preferences:** diet & allergies → celebration (type, date, for whom, note) → pets (species, name,
  weight; the resort's pet policy applies) → preference services.
- **Requests** (status of every order, booking and trip) and **Host** (chat with the Resort Host).
- Install banner (native prompt on Android/desktop, "How" steps on iPhone). Only HTTP 401/404 invalidate a link;
  other failures keep the last data and show "Reconnecting".

### Command Center (`kachava-admin/`)
- **Dashboard** with today's KPIs and guest activity; **alerts** by severity with a chime.
- **Reservations:** create stays and copy magic links; summary with digital check-in, registered guests and
  passport photos (signed preview, HOST_ADMIN only), booking origin (OTA, kachavalux.com, VPO landing, direct,
  manual), rate plan and VPO package, preferences (incl. celebration and pets), trips and folio.
- **Services:** catalog editor (photos, pricing, availability, guest form, package inclusions, booking
  questions, option time windows) and section request queues.
- **Transportation** (trips, providers), **Tasks**, **Villas** (status, Wi-Fi, residence details), **Staff**.
- **Settings:** resort info, airports, stay policies, digital check-in (ID upload, waiver), guest portal content
  and the **Cloudbeds** connection (daily sync at 6:00 AM Cancún plus "Sync now").

### Backend (`kachava-backend/`)
- NestJS 10 / Node 22, ports & adapters (repositories, clock `America/Cancun`, storage, PMS).
- Guests get an allow-listed, guest-safe projection of the stay (ADR-007); staff routes need a staff token.
- Firestore realtime signals tell both apps when to refresh (ADR-012); polling is the fallback.

---

## Architecture

```mermaid
flowchart LR
    subgraph Clients["Firebase Hosting"]
        Guest["Guest portal (Flutter Web)"]
        Admin["Command Center (Flutter Web)"]
    end
    subgraph CloudRun["Cloud Run us-central1 (0..2 instances)"]
        API["NestJS REST API /api/v1"]
    end
    subgraph GCP["Google Cloud"]
        Firestore["Firestore kavacha-db"]
        Storage["Cloud Storage kachava-lux-store"]
    end
    PMS["Cloudbeds API"]
    Guest <-->|"?guestId=uuid"| API
    Admin <-->|"staff token"| API
    API <--> Firestore
    API <-->|"signed URLs"| Storage
    API <-->|"daily sync"| PMS
    Firestore -.->|"realtime signals"| Guest
    Firestore -.->|"realtime signals"| Admin
```

| Layer | Technology |
| :--- | :--- |
| Frontends | Flutter Web (Dart 3), MUJI-based brand design (ADR-013) |
| Backend | NestJS 10, TypeScript, Node 22 Alpine container |
| Data | Firestore `kavacha-db`, Cloud Storage `kachava-lux-store` |
| Infrastructure | Cloud Run (`--min-instances=0`, `--max-instances=2`, 1 vCPU, 512 Mi), Cloud Build, Firebase Hosting, Cloud Scheduler (Cloudbeds sync) |
| Tests | Jest + Supertest, Flutter test, Playwright (`kachava-e2e/`) |

---

## Repository structure

```text
kachava-lux-guest-experience-app/
├── kachava-web/          # Guest portal (Flutter Web): application, core (theme, i18n), data, domain, presentation
├── kachava-admin/        # Command Center (Flutter Web): operations, services, workspaces, components
├── kachava-backend/      # NestJS API: src/{domain, modules, infrastructure, common, provisioning}, test/{unit,e2e}
├── kachava-e2e/          # Playwright suites (run against a local stack)
├── deploy/               # deploy-backend.sh, deploy-hosting.sh, deploy-all.sh, cloudbuild.yaml
├── doc/                  # Specs, ADRs, client inputs (doc/improvements, read-only), feature docs
├── docs/                 # Cloudbeds sync and prestocking plans
├── firebase.json         # Hosting sites, Firestore and Storage rules
└── run-local.sh          # Local stack: emulators + backend + both apps
```

---

## Local development (`./run-local.sh`)

Prerequisites: Node.js 22 + npm, Flutter SDK (web), Java 21 (Firebase emulators), Firebase CLI, Python 3.

```bash
./run-local.sh                  # serves prebuilt web bundles when present, otherwise flutter run
./run-local.sh --dev            # live flutter run -d web-server for both apps
./run-local.sh --backend-only   # emulators + backend only
GUEST_WEB_PORT=3010 ./run-local.sh --dev   # move the guest portal off :3000
```

| Local service | URL |
| :--- | :--- |
| Command Center | http://localhost:3002 |
| Guest portal | http://localhost:3000/?guestId=<uuid> (link from a reservation) |
| Backend | http://localhost:3001/api/v1 |
| Emulator UI | http://127.0.0.1:4005 |

The emulators (project `demo-kachava`) start empty and save to `.local-data/emulator` on `Ctrl+C`; the live
database is never touched. To load the official branding (8 villas, settings, catalog, welcome modal, photos):

```bash
cd kachava-backend
npm run provision:branding:local -- --dry-run   # what would change
npm run provision:branding:local -- --apply     # local emulators only
```

Details: [`master-branding-provisioner.md`](doc/kachava-command-center/master-branding-provisioner.md).

### Quick manual check (local)
1. Command Center → **Reservations** → new reservation → copy the magic link.
2. Open the link: Home greets the guest; open **Expedite Villa Check-In** and add every guest's passport.
3. **1.2 Preferences:** diet, celebration and pets; then book a service (e.g. golf, with its per-player questions)
   and plan the arrival transfer.
4. Back in the Command Center: the alert, the request in its queue (with the guest's answers), the reservation
   summary (registered guests, celebration, pets) and the trip in Transportation.

---

## Tests and static analysis

```bash
cd kachava-backend && npm run typecheck && npm test
cd kachava-web     && dart analyze && flutter test
cd kachava-admin   && dart analyze && flutter test
cd kachava-e2e     && npx playwright test      # needs a running local stack
```

Playwright creates its own guests, villas and services; run it against an isolated stack so your local data
stays clean:

```bash
LOCAL_DATA_DIR=/tmp/kachava-e2e BACKEND_PORT=3111 GUEST_WEB_PORT=3110 ADMIN_WEB_PORT=3112 \
  FIRESTORE_EMULATOR_PORT=8185 STORAGE_EMULATOR_PORT=9299 EMULATOR_UI_PORT=4105 \
  EMULATOR_HUB_PORT=4415 EMULATOR_LOGGING_PORT=4515 ./run-local.sh --backend-only
# web builds pointed at :3111 / emulator :8185, served on :3110 (guest) and :3112 (admin), then:
cd kachava-e2e && E2E_API_BASE_URL=http://localhost:3111/api/v1 E2E_ADMIN_URL=http://localhost:3112 \
  E2E_GUEST_URL=http://localhost:3110 E2E_FIRESTORE_URL=http://127.0.0.1:8185 \
  E2E_STORAGE_URL=http://127.0.0.1:9299 npx playwright test
```

Latest results and the test matrix: [`test-matrix.md`](doc/kachava-command-center/test-matrix.md).

---

## Deployment (owner approval required)

Project `kachava-lux-guest-experience`, region `us-central1`. Deploy only with the owner's approval
(see `AGENTS.md`); production data changes go through dry-run scripts first.

```bash
./deploy/deploy-all.sh        # backend + both hosting sites
./deploy/deploy-backend.sh    # Cloud Build → Cloud Run (also rewrites config/prod.json API_BASE_URL)
./deploy/deploy-hosting.sh    # Flutter release builds → Firebase Hosting
```

Cloudbeds scheduler, Storage CORS and secrets: [`deploy/README.md`](deploy/README.md).
