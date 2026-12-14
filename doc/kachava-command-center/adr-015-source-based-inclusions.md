# ADR-015: What a stay includes depends on where its reservation came from

- Status: accepted (2026-12-14, owner); phase 1 (backend) built on `feat/source-based-inclusions`.
- Supersedes: inclusions by rate plan (STANDARD / VPO) of the Phase 2 package work.
- Input: "Kachava Lux — Reservation Source & Inclusions Structure (v2, December 2026)".

## Context
The team and Matt decided that inclusions follow the **reservation source**, not only the rate plan, and
that VPO guests and Standard-rate guests need two different guest experiences (all-inclusive vs. à la
carte). The VPO package now costs $4,949 USD (5 days / 4 nights). That price only appears outside this
codebase (landing, vpo.kachavalux.com, Master Branding).

## Decision
- **Four sources** on every stay (`StayRecord.source`):
  - `OTA`, with the channel `AIRBNB`, `BOOKING_COM`, `EXPEDIA` or `OTHER_OTA`;
  - `MARKETING_AGENCY`, with the agency name;
  - `DIRECT_STANDARD`;
  - `DIRECT_VPO`.

  `ratePlan` is derived from it (`DIRECT_VPO` → VPO, the rest → STANDARD), so everything built on the
  plan keeps working.
- **Mapping from Cloudbeds** (`sourceFromOrigin`):
  - the VPO landing rate gives `DIRECT_VPO`;
  - a source listed in Settings › Cloudbeds › Marketing agencies (e.g. "SAIL") gives the `AGENCY`
    origin and `MARKETING_AGENCY`, named after the source (phase 5);
  - `ss-` sources give `OTA`, with the channel read from the source name;
  - the booking engine (`s-1`) gives `DIRECT_STANDARD`;
  - any other source (phone, email, walk-in) or no source gives `DIRECT_STANDARD` with
    `needsReview: true`, because it may be an agency.

  A source set by staff
  (`setByStaff`) is never overwritten by the sync.
- **Inclusions stay data.** `PackageInclusion.source` replaces `ratePlan` on each catalog service, and
  keeps quantity, `perNight`, `itemId` and the golf-or-massage `choiceGroup`. The Command Center will
  edit them per service and as a matrix (phase 2): one source of truth.
- **Snapshot per stay.** A stay copies its source's entitlements when it is created. They are rebuilt
  when its source or nights change, always keeping what was already used. Staff can override one stay's
  list (`PATCH /admin/stays/:id` `packageEntitlements`). Later edits of the catalog do not change
  existing stays. The $0 booking, the decrement and the restore on cancellation are unchanged.
- **Approved default matrix** (owner, 2026-12-14):
  - **Every source:** Pillow Menu, Sleep Well Aromatherapy and the Beach Club. Their pricing is
    INCLUDED, so they need no source rule.
  - **OTA and MARKETING_AGENCY:** daily breakfast (decision A).
  - **No standard airport transfer for any source** (decision B).
  - **DIRECT_VPO:** 1 round-trip transfer of the guest's choice (`VPO_TRANSFER`: luxury, SUV or
    Hiace; owner, 2026-12-14), daily breakfast, 1× yacht, 1× Fire & Gather, and 2 golf
    rounds OR 2 × 60-min massages.
  - **Everything else is an extra for every source**, local transportation included.
- **Guest-safe:** the guest stay view adds `reservationSource` and `experienceMode`
  (`PACKAGE` for DIRECT_VPO, `A_LA_CARTE` otherwise), never the OTA or agency name. Guest catalog
  items add `includedInSources`, next to the derived `includedIn` rate plans.
- **Lists:** `GET /admin/stays?source=` filters on the derived field `reservationSource`, with the same
  composite indexes as `bookingChannel`.
- **Migration:** `npm run migrate:reservation-sources` is a dry run unless `--apply`, and production
  also needs `--allow-production`.
  - Stays without a source get the derived one; their entitlements are left as they are.
  - Catalog inclusions by rate plan convert as follows:
    - services the provisioner knows take the approved matrix;
    - any other service converts one to one (VPO → DIRECT_VPO, STANDARD → each Standard source).

## Phases
1. **Backend:** this document.
2. **Command Center** (built on `feat/source-inclusions-command-center`):
   - the source (with OTA channel or agency) on the new-reservation form and the stay summary;
   - a `source=` list filter;
   - a "Review source" flag in the row and the summary, with **Confirm**;
   - "Included in for <source>" per service;
   - Settings › **Source inclusions** (HOST_ADMIN) as a services × sources matrix;
   - per-stay quantities ("Yacht · 0 of 1 used").

   Changing the source rebuilds the inclusions, so quantity edits are sent only when the source is
   unchanged. The stay detail adds `serviceName` to each entitlement.
3. **Guest app** (built on `feat/source-guest-experience`): one codebase, two modes from
   `experienceMode`.
   - **PACKAGE:** Home shows "Your package" (`package-itinerary`) right after the stay dates.
   - **À LA CARTE:** Home shows "Included in your stay" (`stay-included`) after the journey, and only
     when the stay includes something.
   - **Rows:** one per service, with its status:
     - *Scheduled:* a booking or transfer of the service is still in progress.
     - *To schedule:* units are left.
     - *Enjoyed:* nothing is left.
   - **Choice groups:** each group is one row ("Wellness or Golf · choose one"). An option made of
     several services of one section is named by that section.
   - **Service badges:** "Included in your package ✓" or "Included in your stay ✓".
   - **Package-only items:** `forSource(reservationSource)` offers them only to the sources in their
     `includedInSources`.
   - **Welcome modal:** it gains `packageCopy` (eyebrow, headline, story), edited under Settings ›
     Guest portal › "Package stays (VPO)". PACKAGE stays read it, and an empty field falls back to
     the general copy. Modals stored before this change read an empty `packageCopy`.
4. **Rollout tools and docs** (built on `feat/source-defaults-and-samples`):
   - **Provisioner defaults:** they already follow the approved matrix since phase 1.
   - **Migration:** `migrate:reservation-sources` gains `--rebuild-entitlements`. Upcoming and
     in-house stays get what their source includes now; for example, existing OTA stays gain
     breakfast. Each stay keeps the units it already used, and departed stays are not touched. The
     catalog is read as the migration leaves it, so a dry run shows the real outcome.
   - **Sample links:** `sample:source-stays:local` creates one stay per source on the local stack and
     prints each guest link. It is a dry run unless `--apply` and refuses any non-local API.
   - **Runbook:** the production order is in `deploy/README.md`, under "Inclusions by reservation
     source".
5. **Transfer choice and agency sources** (built on `feat/vpo-transfer-choice-agency-sources`):
   - **One VPO transfer, three options:** the owner chose both transfers, only one to pick. The
     luxury round trip joins the `VPO_TRANSFER` choice group (option `LUXURY`) next to the team's
     SUV and Hiace, so using one leaves the others at zero. The guest sees one "or" row.
   - **Agencies from Cloudbeds:** marketing agency bookings arrive with their own Cloudbeds source
     (Juan: "SAIL"). Staff list those source names in Settings › Cloudbeds › Marketing agencies
     (`settings.pms.agencyRule.sourceNames`, up to 20, case and spacing aside). VPO still wins.
     Reservations show the origin "SAIL · Agency" and filter by it. Stays already linked move to
     `MARKETING_AGENCY` on their next sync unless staff set their source.

## Consequences
- The deployed Command Center still sends and reads `ratePlan` inclusions. Ship phase 2 together with
  the backend, and run the migration right after the backend deploy.
- Inclusions per OTA channel or per agency are not configurable yet. The stay stores both, so they can
  be added without changing the data.
