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
Window: modifiedFrom = lastSyncAt - 10 min; first run: checkOutFrom = resort today. Upsert each into pms_reservations.
Linked stay (stay.pms.reservationId): canceled -> stay CANCELLED reason "Cancelled in Cloudbeds"; else apply guest name/
email/phone, guestsCount = adults+children (min 1), dates. If new dates overlap another open stay in that villa (existing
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
