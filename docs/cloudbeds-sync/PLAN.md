# Cloudbeds reservation sync — contract (approved 2026-11-25)
Owner decisions: villa is assigned MANUALLY in Kachava (Cloudbeds has no villa); API key in Secret Manager;
Cloudbeds wins for dates/name/email/phone/guests/cancellation; Kachava keeps villa, celebration, notes, orders, guest link.

## Cloudbeds API (v1.3)
GET https://api.cloudbeds.com/api/v1.3/getReservations, header `x-api-key`. Params: modifiedFrom (datetime),
checkOutFrom (date), pageSize=100, pageNumber, includeGuestsDetails=true, includeAllRooms=true. Response
{success, data[], count, total}. Per item: reservationID, status (not_confirmed|confirmed|canceled|checked_in|
checked_out|no_show), startDate, endDate (YYYY-MM-DD), guestName, adults, children (strings), dateModified,
sourceName, guestList{<id>:{guestEmail, guestPhone, guestCellPhone, isMainGuest?}}, rooms[]{roomTypeName}.
Rate limit 10 req/s. Base URL overridable by env CLOUDBEDS_BASE_URL (local fake). Key: env CLOUDBEDS_API_KEY.

## Backend data
pms_reservations/{reservationId}: PmsReservation {
  reservationId, provider:'CLOUDBEDS', status (Cloudbeds raw), guestName, email|null, phone|null,
  adults:number, children:number, checkIn, checkOut (YYYY-MM-DD), roomTypeName|null, sourceName|null,
  modifiedAt (ISO), syncedAt (ISO), stayId|null, inboxStatus:'PENDING'|'LINKED'|'DISMISSED' }
  PENDING = no stay and status in (not_confirmed, confirmed, checked_in); canceled/no_show/checked_out without stay -> DISMISSED.
StayRecord.pms?: { provider:'CLOUDBEDS', reservationId, syncedAt, conflict: string|null }
ResortSettings.pms: { autoSync:boolean (default false), intervalMinutes: 15|30|60|180|360|720|1440 (default 60),
  lastSyncAt|null, lastSyncStatus:'OK'|'ERROR'|null, lastSyncSummary|null, lastError|null, configured:boolean (read-only: key present) }

## Sync rules
Window: manual sync modifiedFrom = lastSyncAt - 6 h; first run and every scheduled run: checkOutFrom = resort today
(full read, so a change an incremental window missed is caught the next morning). Only scheduled runs set
pms.lastScheduledSyncAt, which decides when the next one is due (a manual sync never skips the 06:00 run). Upsert each into pms_reservations.
Linked stay (stay.pms.reservationId): canceled -> stay CANCELLED reason "Cancelled in Cloudbeds"; else apply guest name/
email/phone, rate plan (Cloudbeds wins; VPO = rate plan name or promo code listed in settings.pms.vpoRule; a new plan or
night count rebuilds entitlements keeping usage), dates, and party: adults as sent; Cloudbeds children have no ages, so
they go to pms.childrenToConfirm (alert once) until the Resort Host sets the split; the same Cloudbeds party keeps that
split. If new dates overlap another open stay in that villa (existing
stayBlocksRange rules) -> do NOT apply dates, set pms.conflict = "DATES_OVERLAP" + operational alert; cleared when ok.
checked_in/checked_out don't change Kachava status. Stays in CHECKED_OUT/EXPIRED/CANCELLED are not modified.
Publish realtime signals (stays + alerts topics) after any sync that changed data.
Summary: {fetched, newPending, updated, cancelled, conflicts, dismissed}.

## Endpoints
POST /admin/pms/sync (HOST_ADMIN) -> {data: summary + lastSyncAt}. 503 "Cloudbeds is not configured" without key;
  502 with message on Cloudbeds failure (lastSyncStatus=ERROR, lastError saved).
GET /admin/pms/reservations?inboxStatus=PENDING&q=&sort=checkIn|-checkIn&page=&pageSize= (any staff) -> standard
  paginated list shape used by other admin lists.
POST /admin/pms/reservations/:reservationId/assign {villaId} (HOST_ADMIN) -> created stay (same shape as POST /admin/stays).
  Reuses AdminService.createReservation (capacity, overlap 409); skips only the "check-in before today" rule.
  Sets stay.pms, inboxStatus LINKED, stayId. 409 if already linked.
POST /internal/pms/sync, header X-Sync-Token == env PMS_SYNC_TOKEN (>=32 chars), else 401. Runs only if
  settings.pms.autoSync and now - lastSyncAt >= intervalMinutes; returns {ran:boolean, summary?}. Public route (no staff JWT).
GET/PATCH /admin/settings include `pms` (PATCH accepts autoSync, intervalMinutes only).
Stay admin views expose `pms` (and folio pmsIntegrated: true when linked).

## Admin UI
Reservations: "Sync with Cloudbeds" button (HOST_ADMIN) + "Last sync X min ago"; tab/filter "To assign (N)" listing
PENDING with search/sort/pagination; row -> panel with guest, dates, adults/children, room type, source, status and
"Assign villa" using available_villa_field.dart for those dates. Stay detail: "Cloudbeds #ID" chip + conflict warning.
Settings: "Cloudbeds" section: auto-sync switch, frequency select, last sync/status/error, connection text
(Connected / No API key) with InfoTooltip. EN/ES, MUJI, keys stable.

## Amendment 1 (2026-11-25) — villa suggestion, clearer inbox, daily check
Real data: Cloudbeds has 8 physical rooms (getRooms: roomID/roomName/roomTypeName, e.g. 668083-0 "KAN(1)" "Villa Ka'an — Heaven");
Kachava villas are "Villa 101..108"/"Villa Selva", so names don't match. Owner: suggest the villa; staff confirms.
- Villa gets optional `pmsRoom: {roomId, roomName, roomTypeName} | null` (create/update; one villa per roomId, else 409).
- GET /admin/pms/rooms (HOST_ADMIN) -> {data:[{roomId, roomName, roomTypeName}]}; 503 not configured, 502 Cloudbeds failure.
- PmsReservation gains `roomId` (first non-empty rooms[].roomID, else null). Inbox rows add `suggestedVillaId`:
  villa whose pmsRoom.roomId == roomId; else the only villa whose pmsRoom.roomTypeName == roomTypeName; else null.
- Scheduler runs daily (06:00 America/Cancun). Env PMS_SCHEDULER_EVERY_MINUTES (default 1440) is exposed read-only as
  settings.pms.checkEveryMinutes; PATCH rejects intervalMinutes below it (400); default intervalMinutes = 1440.
  isDue tolerates 5 min early so a daily trigger is not skipped by seconds.
- Admin UX: assign panel leads with one line "From Cloudbeds · choose the villa to create the stay", villa picker first
  (pre-selected with the suggestion + "Suggested from the Cloudbeds room"), button "Create stay"; Cloudbeds facts below.
  Inbox column "Suggested villa". Sync result with new pending shows "See N to assign" (switches tab).
  Villa form: "Cloudbeds room" select (from /admin/pms/rooms, "None"), InfoTooltip. Settings frequency lists only
  options >= checkEveryMinutes; a single option renders as text ("Every 24 h") with InfoTooltip.

## Amendment 2 (2026-12-10) — booking origin (US-12)
Verified on real Cloudbeds: every reservation has `sourceID` + `sourceName`; OTA sources are `ss-*` (getSources
isThirdParty), the booking engine is `s-1`, other `s-*` are internal (Walk-In s-2, Phone s-3, Email s-5, courtesies).
- `bookingOriginOf` (domain/pms/booking-origin.ts) -> `{channel,label}`: VPO rate -> VPO "Landing VPO" (wins over source);
  `ss-*` -> OTA sourceName; `s-1` -> WEBSITE "kachavalux.com"; other -> DIRECT sourceName; no sourceID -> null.
- PmsReservation gains `sourceId`, `origin`; `stay.pms.origin` is written on assign and on every sync (Cloudbeds wins;
  a missing source keeps the stored one; closed stays untouched). Stay rows/detail expose `origin` (MANUAL "Kachava"
  without pms; null for a linked stay not re-synced yet).
- VPO rate ids only grow: `settings.pms.vpoRateIds` = stored ∪ getRatePlans(promoCode) per run (not exposed by the API),
  so a VPO booking keeps its plan when the rate stops selling in the queried range. The promo lookup asks from
  resort today to the last check-out (past dates answer "No rate found") and a failed lookup is only logged:
  the sync goes on with the stored rate ids and the rate plan names (2026-12-12 06:00 run failed on this).
- `GET /admin/stays?origin=OTA|WEBSITE|VPO|DIRECT|MANUAL` filters the derived storage-only field `bookingChannel`
  (32 composite indexes in firestore.indexes.json; deploy indexes BEFORE the backend).
- Rollout: deploy indexes -> backend -> admin; `npm run backfill:booking-channel -- --dry-run` then for real (manual
  stays); one full resync (`settings.pms.lastSyncAt = null`, then Sync) so linked stays get their origin.
