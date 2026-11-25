# Black-box report: Cloudbeds reservation sync (admin, Chromium via Chrome channel, CanvasKit semantics)
Verdict: PASSED (9/9 journeys). check_evidence.py: PASS (375, 768, 1280, 1920 + real data). Overflow-X 0px on 3 screens x 4 widths.
Errors: 0 pageerror, 0 console errors, 0 unexpected 4xx/5xx. Only deliberate: 422 on assign (J4) and 401 on /internal (J9).
- J1 PASS: button "Sync with Cloudbeds" + "Last sync 2 min ago"; click -> POST /admin/pms/sync 201, "0 new to assign . 0 updated . 0 cancelled . 0 conflicts".
- J2 PASS: "To assign (3)" lists Laura/Tom/Ana; search "Tom" -> 1 row; Arrival sort toggles asc/desc (Ana, Tom, Laura). Panel: laura@example.com, +52 998 000 0000, Dec 5-9, 2/1, Villa Deluxe, Booking.com, status Confirmed.
- J3 PASS: Laura -> Villa Cenote: stay opened, chip "Cloudbeds #CB1001", inbox 3->2, stay in list (Dec 5-9, Pre-arrival), toast "Villa assigned".
- J4 PASS: Tom (4 adults) -> Villa Brisa (cap 2): POST assign 422, inline "Villa Villa Brisa hosts at most 2 guests"; stays 6 -> 6.
- J5 PASS: endDate 12-10 + name "Laura Méndez Ríos": summary "1 updated"; stay shows new name, Dec 5-Dec 10 (5 nights).
- J6 PASS: Ana (CB1003) -> Cenote; CB1001 moved to 12-26..12-30; sync "1 conflicts"; Laura keeps Dec 5-Dec 10 and shows "Dates changed in Cloudbeds overlap another stay - review the villa".
  Bonus PASS: after Ana cancelled, next sync "0 conflicts", conflict cleared, dates applied (12-26..12-30, pms.conflict null).
- J7 PASS: CB1003 canceled -> sync "1 cancelled"; Ana's stay CANCELLED, reason "Cancelled in Cloudbeds" (list + panel + API). Note: that same sync still reported "1 conflicts" (Laura, order-dependent), cleared next sync.
- J8 PASS: Settings > Cloudbeds: Connected, auto-sync switch, 7 options 15 min/30 min/1 h/3 h/6 h/12 h/24 h. Switch on + 30 min autosaves ("Saved", no Save button); after fresh reload and GET /admin/settings: autoSync true, intervalMinutes 30. Last sync "Nov 25 . 12:11" (Cancun time) + Status OK.
- J9 PASS: no token -> 401 "Invalid sync token." (wrong token also 401); right token -> 201 {ran:false}. PATCH pms.intervalMinutes 15 -> 200; token call again {ran:false}: last sync was ~3 min old (<15 min), cannot be aged, so ran:true NOT exercised. Settings left at autoSync=true, 15 min.
Defects (ranked):
1. Low: assign error text duplicates "Villa": "Villa Villa Brisa hosts at most 2 guests" (backend message prefix + villa name).
2. Low: "Assign villa" picker lists 8 of 10 villas: Villa Ámbar (status OCCUPIED, free on Dec dates) and Villa Luna (MAINTENANCE) are absent. Likely filters by current operational status, not by the reservation dates; confirm intent.
3. Low: sync summary can show a conflict that the same run resolves (J7, stale until next sync). Also POST /internal/pms/sync returns 201 not 200 (cosmetic).
4. Cosmetic 375px: sync bar wraps, info icon orphaned on its own line; header title truncates ("Reservati..."); row panel columns collapse to name + dates.
Evidence dir: /Users/jggomez/Documents/jggomez/consultorias/kachava/kachava-lux-guest-experience-app/docs/cloudbeds-sync/evidence/ (reservations-sync-bar-/to-assign-/settings-cloudbeds-<w>x<h>.png, j1..j8 1440 shots, run-*.json).
State left: fake file CB1001 now 12-26..12-30 "Laura Méndez Ríos", CB1003 canceled; Tom still pending; Laura's stay and Ana's (cancelled) exist in the emulator.
Method note: drivers were ad-hoc Playwright scripts in the session scratchpad (not tests/e2e/), since editing test code was disallowed; manifests recorded with e2e_recorder.
