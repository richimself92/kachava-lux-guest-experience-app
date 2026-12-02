# Kachava Lux — DESIGN.md
Version: 2.1 | 1 December 2026
Status: v2.1 (owner instruction, 1 Dec 2026) adopts the official **Kachava Lux Brand Assets** (`Kachava Lux - Brand Assets/` in the repo root): the brand color palette for both apps, and the brand typography, marks, botanicals and villa photography for the Guest Experience App ("Luxury Sanctuary" look). The MUJI structure of v2.0 (paper, hairlines, no shadows, quiet motion) still applies. Navigation, modules, content and roles from v1.0 are unchanged.

## Scope and precedence
This file governs the **Staff Command Center** and, for the visual layer (tokens, type, edges, motion), the **Guest Experience App**. The guest app keeps its own information architecture and numbered journey. Sources of the visual layer: the official `Kachava Lux - Brand Assets/` (palette, typography, marks, illustration; they win where they differ from the guide) and `doc/MUJI Design Implementation Guide.md` (structure: paper, hairlines, no shadows, quiet motion; where v1.0 and the guide differed, the guide wins). Material Design 3 is the reference for interaction, accessibility, states, navigation and components; this file defines Kachava-specific choices. Do not assume this is a Google-authored specification or that Google Labs DESIGN.md mandates this schema.

Priority: security and accessibility > existing working functionality > this file > design references. The approved Digital Product Library governs names, copy, photography and operational facts. If sources conflict, stop and ask the product owner.

## Design philosophy
MUJI / Kenya Hara: a calm, efficient tool with high information clarity and low visual noise. When in doubt, remove rather than add. Seven rules:

1. **Paper, never white.** Ivory paper page (#F3EFE6); pure #FFFFFF is not used for app surfaces.
2. **One accent.** Earth brown (#705836) is the only interactive accent. Botanical olive and heritage gold are decorative only (rules, ornaments, illustrations), never text or buttons. Status colors only carry meaning and are muted. Green is never a decorative brand color.
3. **Rules, not boxes.** Separate content with 1px rules instead of fills and shadows: subtle hairline (#DDD4C3) for dividers, champagne (#C7B79E) for borders.
4. **Architectural edges.** 2px corners on controls (buttons, inputs, chips, status labels); 4px on larger surfaces (cards, dialogs, sheets, photos). No pills (only genuinely round things: dots, avatars, step numbers).
5. **No shadows.** Depth comes from a lighter surface and a 1px border; elevation is always 0.
6. **Quiet type.** Two families, weights 400 and 500, small letter-spaced uppercase labels for hierarchy.
7. **Imperceptible motion.** ~220ms fades only; no slides, bounces or scale.

## Design tokens (both apps)
Define every color once as a token; never write a hex value in a widget.

Palette source: `Kachava Lux - Brand Assets/4. Color Palette/KachavaLux_Colors.pdf`.

```css
:root {
  --kl-color-paper: #F3EFE6;       /* ivory page background, browser theme-color */
  --kl-color-surface: #FAF8F4;     /* tables, dialogs, inputs, sheets; text on brown */
  --kl-color-wash: #ECE6DA;        /* hover, quiet fills, selected nav */
  --kl-color-ink: #2C241B;         /* warm ink: primary text, focus outline */
  --kl-color-muted: #6A5A46;       /* secondary text, labels */
  --kl-color-faint: #A69A85;       /* placeholder, disabled */
  --kl-color-line: #DDD4C3;        /* subtle hairline: dividers, app/tab bar rules */
  --kl-color-line-strong: #C7B79E; /* champagne sand: 1px borders of cards, inputs, outlines */
  --kl-color-brand: #705836;       /* primary earth brown, the single accent */
  --kl-color-brand-deep: #51412C;  /* primary hover */
  --kl-color-olive: #A49B70;       /* botanical olive, decorative only */
  --kl-color-gold: #AD7800;        /* heritage gold, decorative only */
  --kl-color-gold-editorial: #AC8952; /* warm editorial gold, decorative only */
  --kl-color-pending: #8F611A;     /* ochre: unreviewed / high priority */
  --kl-color-info: #3F5A7A;        /* ink blue: acknowledged / in progress */
  --kl-color-ok: #4F6B3A;          /* moss: completed */
  --kl-color-danger: #A8322D;      /* brick: urgent, overdue, errors */
  --kl-color-plum: #6E4E6B;        /* on hold */
  --kl-radius: 2px;                /* controls */
  --kl-radius-large: 4px;          /* cards, dialogs, sheets, photos */
  --kl-motion: 220ms cubic-bezier(0.2, 0, 0, 1);
  /* Guest Experience App */
  --kl-font-display: "Libre Baskerville", Georgia, serif;
  --kl-font-body: "Libre Franklin", "Helvetica Neue", Arial, sans-serif;
  /* Staff Command Center (dense operational UI) */
  --kl-admin-font-display: "Zen Kaku Gothic New", "Noto Sans", sans-serif;
  --kl-admin-font-body: "Noto Sans", "Helvetica Neue", Arial, sans-serif;
}
```

Contrast on paper / surface / wash (WCAG): ink 13.3 / 14.4 / 12.3; muted 5.8 / 6.3 / 5.3; brand 5.8 / 6.3 / 5.4; surface text on brand 6.3 and on brand-deep 9.2. Olive (2.4), gold (3.4), editorial gold (2.8) and champagne (1.7) are below 4.5:1 and therefore never carry text.

### Color roles
- Paper: page background. Surface: tables, dialogs, inputs. Wash: hover and quiet fills.
- Brown: primary buttons (one per screen) and the active-navigation marker. Light text on brown.
- Each status color has a `-wash` background and `-line` border; a status label always uses all three (text, wash, line). Status text on its wash meets WCAG AA.
- Never use a cool grey next to the warm accent; never substitute brown for an error state.
- Focus: 1.5px ink outline with 2px offset, always visible.

## Typography
**Guest Experience App:** the official brand fonts from `Kachava Lux - Brand Assets/5. Typography/` (OFL, bundled in `kachava-web/assets/fonts/`): **Libre Baskerville** (Regular, Italic, Bold) for editorial titles and headings, **Libre Franklin** (variable, upright and italic) for body text, buttons, inputs and labels.
- Guest headings: Libre Baskerville at 400, letter-spacing 0.01em (Baskerville ships 400/700; 700 only for bold inside rich text). Text styles are >= 14px and AA on paper and surface; inputs 16px.
- Guest `klLabel`: Libre Franklin 12px, 500, 0.14em, uppercase, muted (tracked serif caps lose legibility at small sizes).

**Staff Command Center:** **Zen Kaku Gothic New** for titles and labels, **Noto Sans** for body text (OFL, bundled as assets, subset to Latin incl. Spanish), kept for dense operational tables.
- Weights 400 for text and 500 for emphasis; no 600/700 (600 only for bold inside rich text).
- Headings: display font, weight 500, letter-spacing 0.02em.
- Page titles: 26px on phones, 32px from 600px wide. Body and table cells 14px; supporting text 12px minimum.
- Signature label (`klLabel`): display font, 11px, weight 500, letter-spacing 0.14em, uppercase, muted. Used for section eyebrows ("02 — Status"), form labels, table headers and metric labels; never as numeric prefixes in the navigation.
- Tabular figures wherever numbers sit in columns or update live (counts, prices, dates, times).
- Inputs use 16px text on touch screens (no iOS zoom).

## Brand marks, illustration and photography (Guest Experience App)
Web-sized copies of the official assets live in `kachava-web/assets/brand/` (`KachavaBrandAssets`):
- **Top app bar:** the Mandala isotype + "KACHAVA LUX" logotype lockup (`2. Isotype/Isotype 1`, `1. Logotype/1. Principal/Logotype 1`, earth brown), read by screen readers as "Kachava Lux", next to the refresh control and the `EN | ES` toggle. The villa name lives in the Home strip.
- **Composition:** isotype + logotype + "Private Residences & Spa" (`3. Composition/Composition 1`) for larger brand moments.
- **Botanicals:** beige motifs from `6. Illustration/2. Beige Illustration` as quiet, decorative ornaments (excluded from semantics), never behind text. The green illustration set is not used.
- **Villa photography:** a low 4:1 architectural villa band (4px corners, 1px champagne border) opens Home so the journey stays above the fold; the bundled facade is the default until stays carry their own villa photo. Images are decoded at their display size.

## Navigation
Use this exact information architecture; no numeric prefixes:

- Dashboard
- GUEST OPERATIONS: Reservations, Guests, Residences
- HOSPITALITY: Services, Experiences, Dining, Transportation, Wellness
- OPERATIONS: Tasks, Notifications
- TEAM: Resort Hosts, Staff

Use a persistent desktop sidebar and an accessible compact/mobile navigation pattern. Selected item: wash background plus a 1px brown rule on its left edge. Counts are plain tabular numbers (ochre when actionable), not pills. Section headings are labels, not clickable duplicate destinations. Badges only for actionable counts.

## Dashboard
Place operational overview first, then activity and exceptions:
1. Current local property date and selected reporting period.
2. Arrivals, Departures, In House, Villa Nights, Reservations, Cancellations, Overbookings.
3. Occupancy %, Available Units, Reserved Units, Out of Service and Blocked Dates.
4. Today's guest activity table: Guest, Residence, Stay, Status, Assigned Resort Host, Notes.
5. Open Requests and Tasks, then Notifications and urgent Alerts.

Do not fabricate metrics. Use existing verified data sources; if Cloudbeds integration is unavailable, label metrics unavailable rather than simulating live production values. Clearly define metric formulas and date boundaries with Juan.

## Module responsibilities
**Reservations:** search, filter, arrival/departure, reservation state, assigned Resort Host; source of truth must be confirmed before editing.
**Guests:** guest profile, communication, language, approved preferences, linked stays and requests; protect sensitive information.
**Residences:** eight-unit inventory, category, occupancy, housekeeping status, out-of-service/blocked periods.
**Services:** shared catalog, approval/visibility, bilingual copy, inclusion/pricing and request rules.
**Experiences:** guest-facing curated experiences and operational bookings.
**Dining:** breakfast and special dining requests, scheduling and dietary needs with appropriate access controls.
**Transportation:** airport/local transfers, timing, flight details where needed, assigned driver and status.
**Wellness:** treatment requests, practitioners, availability and confirmation.
**Tasks:** owner, residence, priority, due time, state, completion evidence.
**Notifications:** event-driven alerts with links to originating records; sound reserved for genuinely urgent guest actions.
**Resort Hosts:** assignment, availability, workload, linked guest conversations.
**Staff:** role and access administration, active status, assigned operational tasks.

Services/Experiences/Dining/Transportation/Wellness should share a coherent service/request data model rather than duplicate unrelated catalogs.

## Interaction and components
- Prefer existing React/UI infrastructure and reusable components. Do not install a new Material UI library without an impact estimate.
- Use consistent top app bar, sidebar, tables, search, filters, dialogs, forms, tabs, buttons, menus and status chips.
- Favor tables for dense operational information. KPI summaries sit in a hairline grid (cells on a line-colored background with 1px gaps), not separate cards.
- Section blocks use a 1px top rule; callouts use a 2px left rule in the status color. Tabs and segmented switches are text-only (selected = ink with a bottom rule).
- Buttons: primary filled brown (one per screen), secondary outlined, quiet underlined text action, 40px square icon buttons. Tap targets 44px primary / 40px secondary.
- Radius 2px everywhere, elevation 0, no shadows. Dialogs become full-screen sheets on phones with a sticky footer above the safe area.
- Provide loading, empty, success, error and disabled states; never show fake success.
- Confirm destructive actions. Support keyboard focus and navigation.
- Meet WCAG 2.2 AA where applicable; test contrast, focus visibility, keyboard operation, zoom and mobile responsiveness.
- Use the project's existing icon set (Material) consistently with a light stroke; never inside filled circles; do not mix unrelated icon families. Icons must have accessible labels when used without text.

## Content and terminology
- Use **Resort Host**, not **Concierge**, throughout guest- and staff-facing product UI.
- Accommodations are always **Villa / Villas** (ES: villa / villas), never **Room / Rooms / Habitación**, including labels for Cloudbeds records (e.g. "Cloudbeds villa"). Enforced by `kachava-web/test/no_hardcoded_content_test.dart` and `kachava-admin/test/terminology_test.dart`.
- Use approved EN/ES strings; do not machine-invent Spanish translations or copy.
- Do not invent residence names, amenities, guest profiles, providers, service inclusions, prices, lead times or booking guarantees.
- Photography and logos must come from the approved Digital Product Library with confirmed usage rights.
- Display only production-approved catalog items to guests.

## Roles and security
Preserve role-based access: Master Admin, Resort Host and Housekeeping for current scope. Resort Host assignment may use round-robin among available hosts, subject to backend design and admin override. This is a **functional requirement**, not a styling change. Do not expose all guest data to every staff user.

## Engineering workflow for Juan
1. Audit frontend stack, current tokens/components, existing data sources and deployment architecture.
2. Create a dedicated branch (suggested `feature/kachava-command-center-design`) and add this file at repository root.
3. Map these tokens to the existing styling solution; do not create competing token systems.
4. Implement a narrow pilot: sidebar and Dashboard visual structure using existing functionality.
5. Share desktop/mobile screenshots and a concise list of changed files for approval.
6. After approval, extend reusable components to other modules. Estimate backend-dependent work separately.

### Explicit non-goals
Do not migrate Firebase/GCP, alter IAM/security rules, change API contracts, rewrite reservation logic, change database schema, or deploy to production as part of a design-only pull request. These require separate scoped approval.

## Acceptance checklist
- [ ] Exact navigation hierarchy and no numeric prefixes
- [ ] Guest app: Libre Baskerville + Libre Franklin; Command Center: Zen Kaku Gothic New + Noto Sans; weights 400/500 only
- [ ] Ivory paper (#F3EFE6), one earth-brown accent (#705836), decorative olive/gold only, muted status colors with wash/line
- [ ] 1px champagne borders and subtle hairlines, 2px controls / 4px surfaces, no shadows, fades only
- [ ] Guest app bar shows the official isotype + logotype lockup
- [ ] Resort Host and Villa terminology in UI
- [ ] EN/ES strings preserve approved wording
- [ ] Keyboard, contrast, mobile and empty/error states reviewed
- [ ] Existing business logic and production configuration unchanged
- [ ] Before/after screenshots approved by Kachava

## References
- Material Design 3: https://m3.material.io/
- Google Labs design.md: https://github.com/google-labs-code/design.md
- Kachava Lux Digital Product Library: company-controlled Google Drive folder (link to be added by owner)
