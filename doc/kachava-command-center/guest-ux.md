# Guest portal UX: guided numbered journey (`web/`)
Owner decision (2026-11-02, binding): keep numbered steps. Source: [`plan.md`](plan.md) "Portal del huésped". Own brand look (Libre Baskerville / Libre Franklin, palette in `web/lib/core/theme/`); root `DESIGN.md` is admin-only. Minimal text: labels 1-3 words, explanations only in ⓘ. Nothing hardcoded: content comes from the catalog, Settings and the stay.

## 1. Information architecture
- **Tabs (4, bottom, no "all screens" drawer):** Home (journey) · Services · Requests (title "My requests") · Host (title "Resort Host": chat + real photo). Dot only for a real unread message or a request needing action.
- **Journey** = one pure function `buildJourney(stay, catalog, requests, skips, resortToday)`. Home rows, screen titles and Requests references read its output, so numbers cannot disagree.
- **Steps (fixed):** 1 Before arrival · 2 During stay · 3 Departure. **Core tasks (fixed slots):** 1.1 Flight & transfer (TRIP wizard, incl. "I arrange my own") · 1.2 Preferences (wizard: diet & allergies with explicit "None", then one page per active PREFERENCE service) · 3.1 Departure transfer · 3.2 Rate stay (optional). A core task shows only if its config exists (airports in Settings, active transport service): no dead rows.
- **Catalog tasks:** one task per *section* (a section with one service is named after it), from ACTIVE services by `offeredWhen`: before → Step 1, during → Step 2, both → Steps 1 and 2 (done state shared). PREFERENCE services live inside 1.2.
- **Numbering `step.task`:** core slots first, then catalog tasks by admin section order, then name; computed on read, never stored. Core numbers never move; a new section appends at its admin position; a disabled one vanishes and only rows after it shift; its past requests stay in Requests (snapshot name). An open task keeps its number until closed; the journey refreshes on Home focus, never mid-form.

## 2. Home journey
- Top strip: villa, dates, Wi-Fi (tap = reveal + real clipboard copy). No hero, no stat cards, no sentence subtitles.
- **Open step by resort date** (`America/Cancun`, adr-005): before check-in → Step 1; from check-in → Step 2; Step 3 from check-out minus max(departure-transfer lead time, 1 day). If the open step has nothing pending, open the next with pending tasks; none left → "All set ✓". Accordion: one step open, others collapsed; every header is a button (`aria-expanded`), never dead text (`SPECIFICATION.md` §137). No step is locked by date (owner decision, 2026-12-10): guests can fill During stay and Departure tasks before arriving; the date only picks which step opens first.
- **Progress per step:** "2 of 4" + bar. States by shape + word, never color alone: pending (number in ring) · in progress (half ring, "Draft": wizard/cart started, saved per guest) · done (✓ + one-line summary, e.g. "AA 1482 · Nov 3"). Staff progress lives in Requests, not here.
- **Next** (sticky primary above the tab bar): "Next: 1.3 Villa stocking" opens the first pending task of the open step, then of the next opened step; hidden when done. **Not now** (text button, 48px) skips a pending task; skipped tasks leave the count ("2 of 3"), sink as "Skipped" and stay tappable (stored on the stay: backend `skippedTaskIds`).
- **10+ services in a step:** rows are sections, not services ("Dining 6"); at most 5 rows (`journeyMaxRows`), then "See all 7" expands inline. A row opens Services filtered to that section, titled "2.1 Dining"; Back returns to the same open step.

### 2a. Welcome modal (first visit) — 2026-12-02
- **What:** a one-time welcome with a short story ("a private villa is only the beginning") and a carousel of the services beyond lodging. All copy and slides are data (`ResortSettings.portalContent.welcomeModal`: `enabled`, `eyebrow`, `headline` with `{firstName}`, `story`, `slides` reusing `FeaturedSlide`); the web only owns generic controls (`WelcomeL10n`). Edited in Command Center › Settings › Guest portal › Welcome modal; provisioned by the master branding provisioner (see [`master-branding-provisioner.md`](master-branding-provisioner.md)).
- **When:** opens by itself once per guest and device (`DevicePrefs` `kachava_welcome_seen_<guestId>`), only when enabled, with at least one slide that has a photo, and for an upcoming or in-house stay (never checked out / cancelled). "Discover your stay" under the Home hero replays it. Disabled by default, so an unconfigured resort shows nothing.
- **Layout:** full-screen sheet on phones (< 600px), centered 4px dialog (max 560) on wider screens. Mandala + eyebrow on a 1px editorial-gold rule (decorative) + close · Libre Baskerville headline · story · photograph 4:5 on phones / 16:10 wider with the service title over a warm scrim (AA). The slide controls (prev / 2px bars / "2 / 6" / next) and both actions stay pinned at the bottom so they are always in reach on a phone; the story and photo scroll.
- **Actions:** `welcome-modal-primary` "Personalize my stay" opens the next pending journey task (or brings the reservation hero into view when all is set); `welcome-modal-dismiss` "Explore my villa portal" closes. Esc, close and the barrier also close; it is marked seen however it closes.
- **Robustness:** a slide whose photo cannot load is skipped (precache, never a blank frame); the eyebrow shortens with an ellipsis instead of overflowing on narrow phones; reduced motion skips the 220ms fade and page animation; slide changes are announced ("Slide 2 of 6").

### 2b. All set (journey completed) — 2026-12-02
- When nothing is pending, the reservation photo becomes the celebration: 4:5 on phones (< 600px), 16:10 wider, with `journey-all-set` "All set · Your private villa awaits" / "Todo listo · Tu villa privada te espera", the villa name, its category and "Check-In · <day>" over the scrim. The steps start collapsed (still expandable; `step-N` keys unchanged). The old "All set ✓" line above the steps was removed.

### 2c. Home hero and install — 2026-12-10
- **Hero title** = the welcome modal greeting: `portalContent.welcomeTitle` "Welcome to Kachava Lux, {firstName}" (first word of the reservation name; Settings shows the `{firstName}` hint). Modal story: "Your private villa in the Riviera Maya jungle is only the beginning…".
- **Install:** Android/desktop Chrome use the native prompt. iPhone/iPad Safari has none, so the banner is tappable with a "How" button that opens the Add to Home Screen steps (Share → Add to Home Screen → Add).

## Digital check-in (owner decisions, 2026-12-10)
- **When:** "Expedite Villa Check-In" shows any time before arrival (no day window; `checkInDaysBeforeArrival` is kept in settings but no longer used, and its Command Center field was removed).
- **Steps:** confirm the stay → **Guests** → release waiver (when required). Guests has one card per person on the reservation (`guestsCount`), lead guest first and prefilled with the reservation name: full name (as on passport), nationality, date of birth, passport number and, when `allowGuestIdUpload` is on, a passport photo.
- **Required (owner decision, 2026-12-11):** every guest on the reservation (a reservation for 5 needs 5 passports), each with every field plus the photo when the resort asks for one. The server requires `guestsCount` complete entries and also accepts the passports of Cloudbeds children whose ages staff have not confirmed yet (`pms.childrenToConfirm`); each guest needs their own photo. Every upload gets a unique storage name (`<uuid>-<file>`; iPhones name every photo `image.jpg`), and two guests may not share one photo path.
- **Production (2026-12-10):** `allowGuestIdUpload` and `requireReleaseWaiver` are on, with the EN/ES waiver text in Settings › Digital check-in (applied with owner approval; only those three fields).
- **Privacy:** passport data never returns to the guest app (only `partyGuestsCount`); staff see it under Reservations → Summary → "Registered guests", and HOST_ADMIN opens each passport photo through a signed link (`GET /admin/stays/:id/id-document?guest=<n>`).

## Team feedback round — 2026-12-11
- **Transfers (TRIP wizard):** times come from lists, never typed: landing / flight time every 15 min; local pickups every 30 min inside the guest pickup window (04:00–22:00, `transferOptions` on `GET /stays/:uuid`). Departures add International / Domestic and a villa pickup list: suggested = flight − airport buffer (Settings: CUN 5 h, TQO 4 h = drive + 3 h; domestic −1 h), rounded down to 30 min, and up to 3 h earlier, never later (server-checked). Arrivals: the driver waits from the landing time. Passengers stop at the largest vehicle (Toyota Hiace, 10); vehicles that do not fit hide (SUV ≤ 6); more than 10 = message the Resort Host.
- **Vehicles (data):** "Cadillac Escalade" → **SUV** (6 passengers); **Toyota Hiace** (10, certified partners, price on request); VPO includes the SUV **or** the Hiace (choice group `VPO_TRANSFER`).
- **Service questions (`questions` on a service, `timeWindow` on an option):** asked after the booking form, once per booking or once per guest ("Guest 1 of 2"), with follow-ups (`showIf`). Answers go in the booking's `metadata.answers` / `guestAnswers`; staff read `answerSummary` in the request notes. Editable in Command Center › Services › Booking questions, and Option › More options › Bookable times.
  - Golf: options 9 holes $166, 18 holes $299 / $259 / $209 per player (morning 07:00–11:40, midday 12:00–13:40, afternoon 14:00–16:00 for 18 holes); tee times every 20 min 07:00–18:20 (a list when there are more than 8); per player: handicap, club rental (additional cost) → clubs (right/left), shaft (stiff/flexible), junior → child's height.
  - Pillow menu: bedroom(s) — Master King · Queen Suite 1 · Queen Suite 2 (options limited by the villa's bedrooms).
- **Breakfast (data):** dining room; per person one main dish, fresh juice, coffee or tea and fresh fruit; one bread basket per reservation.
- **1.2 Preferences:** diet & allergies → **Celebration** (birthday, anniversary, honeymoon, proposal, other or "Nothing this time"; date, for whom, note) → **Pets** (yes/no; species, name, weight in lb; note; the Settings pet policy, 2 pets / 20 lb, is enforced by the server) → preference services. Staff see one line of each (Reservations › Preferences / Summary).

## Client round — 2026-12-21
- **Content is staff-owned:** names, descriptions and photos (Fire & Gather flank steak, Private Yoga, Art of Celebration, Tulum-only transport + disclaimer, bottle and aromatherapy photos, duplicate-looking pre-stocking items) are edited by the team in the Command Center; code only decides how they render.
- **Package choice rows** ("Golf or Massages"): tapping asks which option, then opens that service's detail (or its section when the option spans several services). Before, it opened the Services tab on whatever section was last used (often In-Villa).
- **Product photos** (preference choices, order rows, vehicles, transfer cards) use `BoxFit.contain` on the wash so bottles, pillows and SUVs show whole; scenic covers still fill their card.
- **Pillow bedroom:** on a single-choice PREFERENCE service, its top-level CHOICE / MULTI_CHOICE questions (the bedroom) render as chips inside the chosen card, options limited by the villa's bedrooms (`minVillaBedrooms`). Changing only the bedroom re-books the saved choice with the new answers.
- **Vehicles by bags:** a vehicle shows only when it fits both the passengers and the bags (`capacity.luggage`; SUV ≤ 6 bags); a selected vehicle that no longer fits is cleared.
- **Lux Bar mixers:** `bar.mixersPerBottle` (Command Center › Services › type fields, "Free mixers per bottle"); the bar's items priced at $0 are the mixers. The guest sees "Each bottle includes 6 mixers…" and "3 of 6 selected"; mixer steppers stop at bottles × 6, fewer bottles give mixers back (last first), and the server rejects more (422). Footer: "1 bottle · 3 mixers included · $92.71 USD".
- **Orders send their question answers:** `PUT /orders/:serviceId` now carries `answers` (the required pre-stocking "Substitution preference" was dropped, so every pre-stocking order was 422).
- **Pre-stocking = the chef's price list** ("Kachava_Lux_Costeo_PreStock_Minibar_Cotizado 14,dic.xlsx"): 93 Pre-Stock products + 12 Minibar drinks (`PSC-001`..`PSC-105`, `prestocking-official.data.ts` → `doc/catalog/prestocking-official.json`). Guests see the chef's sale price (MXN, cost × 3) in USD at 19.94 MXN/USD (`PRESTOCKING_USD_RATE_MXN`); the cost stays admin-only. Each row shows "Brand · Presentation" under the name, grouped by category. The service is priced by item (`FIXED`); the import disables every other item (the earlier `PS-` food and drinks). The 14 Personal Care items stay (`PS-113`..`PS-126`, owner 2026-12-21) without a price: in a VILLA_STOCKING service an unpriced product is quoted by the Resort Host (null line, order total "to confirm") instead of refused. The import file's `service.pricing` sets the mode and note.
- **Pillow bedroom question:** `bedroom` (required): Master Bedroom (Room 1), Guest Bedroom (Room 2, ≥ 2 bedrooms), Guest Bedroom 2 (Room 3, ≥ 3 bedrooms).
- **Breakfast for large villas:** when a booking form hides the guest count, the booking serves the whole reservation and the service's min/max guests no longer apply (production: an 8-guest villa got 422 "At most 6 guests" on In-villa breakfast, whose form never asks for guests). A party size the guest chose is still checked.
- **Rejected writes say why:** "Check the details · <server reason>" instead of the bare line, so a blocked booking can be diagnosed from a screenshot.

## 3. Services tab (large catalogs)
- Top: search (300 ms debounce; name, one line, tags in the current language) + section chips (All · each section; selected = filled + ✓) + "When" chip (Any / Before / During). "All" = section blocks: header + 3 cards + "See all N"; one section = 12 cards + "Show 12 more" (no infinite scroll). Grid: 1 column <640px, 2 at 640-1023, 3 from 1024 (max 960). Live region "12 services"; none → "No results" + "Clear".
- **Card** (whole card is the target): 16:9 photo (box reserved, lazy, alt EN/ES), name (serif), one line (ellipsis), price chip ("Included ✓" · "$45 / person" · "On request"), lead time ("24 h ahead"). No paragraphs.
- **Detail sheet** (bottom sheet on mobile, 480px side panel on desktop; Esc/swipe closes, focus returns to the card): swipe gallery (cover + up to 8, "3/6", arrow keys), price + lead time, 3-line summary + "More", collapsed accordions Includes / Bring / Meeting point / Rules, sticky primary by usage type: Order · Book · Choose · Plan trip. A disabled primary says why in one line.
- **Forms:** up to 4 fields = one page; more = wizard, max 3 fields per page, "Step 2 of 4" + bar, Back keeps data, draft autosaved, "Save & exit".
  - ORDER: items grouped by item category (photo, price, 48px steppers), sticky total "2 items · $38 USD", Review (notes, age check if configured) → "Order". PREFERENCE: choice cards with photo (radio/checkbox), "Save", "Change until Nov 2, 6 PM".
  - BOOKING: date → available time slot → people (min/max) → configured questions → Review → "Book".
  - TRIP (arrival / departure / local; 1.1 and 3.1 preset the type): 1 When (date, time) → 2 Flight (airport from Settings, airline, flight no., terminal optional) → 3 Group (passengers, bags, vehicle cards with photo/price) → 4 Review → "Send". Departure shows the computed pickup time.

## 4. Requests
- One list, newest first, chips All · Active · Done. Row: name, "Nov 4 · 7 PM · 2 guests", status chip (word + icon) and a 4-dot track. Statuses: Received → Confirmed → Preparing (orders, preferences, bookings) / On the way (trips) → Done; plus Cancelled. Never raw enums.
- Tap = sheet: timeline with times, snapshot of name/price/items. While Received: "Change" (prefilled, re-sent) and "Cancel" (one-line confirm "Cancel Lux bar order?", focus on Cancel). After Confirmed: "Ask Host" (chat with the request attached).

## 5. Feedback and states
- Loading: skeletons in the final layout (reserved image boxes, no layout shift), never spinner-only; buttons show "Sending…" and disable. Error: one line + "Retry" in place, form data kept; only 401/403/404 say "Link expired, ask your Resort Host"; 5xx/timeouts keep last data + "Reconnecting".
- Empty (one line + one action): Services "Nothing yet" + "Ask Host"; Requests "No requests" + "Browse services"; Journey "All set ✓".
- Success only after the server confirms (awaited write), never optimistic or fake (today's "copied" toasts copy nothing). Toast: one line, 4 s (errors 8 s + Retry), above the tab bar, `aria-live="polite"`, e.g. "Order sent". Missing ES = "Translation pending", never auto-translated.

## 6. Accessibility and mobile
- Text >= 14px everywhere (tabs too; no uppercase micro-labels), body 16. Text on cream: swap `secondary` (3.5:1) and `mutedMetadata` (4.3:1) for `tertiary` (5.4:1) or `onSurfaceVariant` (8.5:1); `secondary` stays decorative.
- Targets >= 48px (rows, chips, steppers, tabs, EN|ES); primary action sticky in the thumb zone; no horizontal scroll at 320px; safe-area insets. Focus ring 2px `primary`, 2px offset; sheets trap focus; labels like "Step 2 of 3, 1 of 5 done, expanded"; reduced motion disables accordion animation.
- Language: first visit from `navigator.language` (es* → ES, else EN), remembered in localStorage; EN|ES toggle always in the header.

## 7. Wireframes (390px; ✓ done · ◐ in progress · o pending)
```
HOME (step 1 open)                       STEP 2 OPEN (10+ services)
+------------------------------------+   +------------------------------------+
| Villa 3 · Nov 3-8 · Wi-Fi          |   | v 2 During stay      [#---] 1 of 5 |
| v 1 Before arrival   [##--] 2 of 4 |   | o 2.1 Dining                   6 > |
| ✓ 1.1 Flight & transfer            |   | o 2.2 Experiences             12 > |
| ✓ 1.2 Preferences                  |   | ✓ 2.3 Wellness  Spa Nov 5        > |
| o 1.3 Villa stocking               |   | o 2.4 Transport                3 > |
| ◐ 1.4 Wellness               Draft |   | o 2.5 Villa comfort            4 > |
| > 2 During stay      [----] 0 of 5 |   |   See all 7  v                     |
| > 3 Departure        [----] 0 of 1 |   | > 3 Departure        [----] 0 of 1 |
| [   Next: 1.3 Villa stocking >   ] |   | [       Next: 2.1 Dining >       ] |
|              Not now               |   |              Not now               |
| Home   Services  Requests  Host    |   | Home   Services  Requests  Host    |
+------------------------------------+   +------------------------------------+

SERVICES                                 DETAIL SHEET
+------------------------------------+   +------------------------------------+
| [ Search ]                   EN|ES |   | ----                           [X] |
| (All)(Dining)(Wellness)(Trips) >   |   | [ gallery 16:9 ]               3/6 |
| When: Any v                        |   |          < o o * o o o >           |
| Dining                 See all 6 > |   | Lux bar                            |
| +--------------------------------+ |   | [$12-45 / item] [2 h ahead]    (i) |
| | [ photo 16:9 ]                 | |   | Cocktails by the pool.        More |
| | Lux bar                        | |   | v Includes                         |
| | Cocktails by the pool          | |   | > Meeting point                    |
| | $12-45 USD           2 h ahead | |   | > Rules                            |
| +--------------------------------+ |   | [             Order              ] |
| Wellness               See all 4 > |   +------------------------------------+
| Home   Services  Requests  Host    |
+------------------------------------+

TRIP WIZARD, page 2 of 4                 TRIP WIZARD, review
+------------------------------------+   +------------------------------------+
| < 1.1 Flight & transfer            |   | < 1.1 Flight & transfer            |
| Step 2 of 4  [#######-------]      |   | Step 4 of 4  [##############]      |
| Airport        [ CUN       v ]     |   | Review                        Edit |
| Airline        [             ]     |   | Nov 3 · 14:30 · CUN                |
| Flight no.     [ AA 1482     ]     |   | AA 1482 · 3 guests · 4 bags        |
| Terminal (opt) [             ]     |   | SUV (6 seats)              $85 USD |
| [              Next              ] |   | [              Send              ] |
|            Save & exit             |   |            Save & exit             |
+------------------------------------+   +------------------------------------+
```
