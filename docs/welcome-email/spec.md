# Welcome email

## Product
Owner requirements, 2026-12-17 (after the first build):
- A Cloudbeds reservation reaches the Command Center within 2 hours (hourly sync).
- A person approves every welcome email. Office hours are every day 09:00-18:00, resort time: outside them staff are
  **warned, never blocked**. Assigning the villa and approving the email is one flow (the link needs a villa).
- Language is preselected when Cloudbeds gives a hint; staff confirm it in the preview.
- Booking/Expedia guests only get a text asking for their contact details, **without a link** (letter 04 by default).
  Once they answer, staff type the real email and send them the normal welcome email.

## Architecture
Backend and Command Center build against this contract (v2, extends `modules/welcome-email/`).
1. **Guest email by staff.** `PATCH /admin/stays/:id` accepts `email` (valid address, trimmed, max 254). It sets
   `guestProfile.email` and `guestProfile.emailSetByStaff = true`; the Cloudbeds sync then keeps that email (name, phone
   and the rest still follow Cloudbeds). A stay created by staff with an email also sets the flag. `StayDetail` adds
   `emailSetByStaff: boolean`.
2. **Channel.** An OTA stay is `OTA_MESSAGE` / blocker `OTA_STAY` only while `emailSetByStaff` is not true; after that it
   is `EMAIL` like any other stay. `otaLetter` defaults to `04`.
3. **Preview** adds `officeHours: {start:"HH:mm", end:"HH:mm", open:boolean} | null` (null = no time zone configured) and
   `suggestedLanguage: "en" | "es" | null`. `language` in the preview body becomes optional: absent = staff-set stay
   language, else the suggestion, else `en`; the answer carries the `language` used.
4. **Marks.** `POST /admin/stays/:id/welcome-email/mark` body `{mark:"CONTACT_REQUESTED" | "HANDLED" | "REOPEN"}`.
   CONTACT_REQUESTED = staff copied the OTA text (OTA_MESSAGE stays only, else 422). HANDLED = welcomed some other way.
   REOPEN clears the mark. Stored staff-only in `StayRecord.welcomeMark {mark, by, at}`; returned as `welcomeMark` in
   `StayDetail` (null when none). Never in the guest view. Answer: `{welcomeMark}`.
5. **Queue.** `GET /admin/welcome-emails` (HOST_ADMIN, CONCIERGE_STAFF) -> `{officeHours, rows}`; rows are PRE_ARRIVAL
   stays still needing something, by check-in: `{stayId, guestName, villaName, checkIn, checkOut, source, state, since}`.
   `state`: `TO_APPROVE` (valid email, not sent, or last attempt FAILED), `UNCONFIRMED`, `LINK_CHANGED`, `ASK_CONTACT`
   (OTA, text not copied), `WAITING_GUEST` (OTA, CONTACT_REQUESTED), `NO_EMAIL`. Out: SENT with a current link, SENDING,
   HANDLED. Bounded read through the existing `listOpenStays`.
6. **Notice.** When the sync sees a reservation for the first time as PENDING, and it is not the first sync ever, it creates
   one RESERVATION alert (event NEW_RESERVATION): new booking, assign a villa and approve the welcome email. One alert per
   reservation, never repeated by later syncs; `targetRef {type:"PMS_RESERVATION", id:<reservationId>}`.
7. **Settings.** `officeHours {start, end}` in `ResortSettings` (default 09:00-18:00 for stored settings without it),
   editable by HOST_ADMIN through the existing settings PATCH; start < end.
8. **Language hint.** Cloudbeds documents no guest language, only `guestList[].guestCountry` (format undocumented). The
   mapping keeps the main guest's value as `guestCountry` when it is a two-letter code, else null; it is stored on the
   reservation and on the stay's `pms` link. A Spanish-speaking country suggests `es`, any other valid code `en`, null
   nothing. It only preselects: a staff-set `guestProfile.language` always wins. Never in the guest view.
9. **Not confirmed.** The sync keeps `pms.notConfirmed` (Cloudbeds status `not_confirmed`); the queue rows and the
   preview return `notConfirmed: boolean`. Staff are warned, never blocked. Payment and balance are not checked.
10. **Cadence.** Deploy default `PMS_SCHEDULER_EVERY_MINUTES=60`, documented cron `0 * * * *`. Nothing live is changed here.

## Design
Net-new, Command Center only. Tokens from root `DESIGN.md` (paper/surface/wash, brand, 2px controls, 4px dialog, no shadows, 220ms fades); no new tokens. Terms: Resort Host, Villa.
**Placement** (`reservation_summary_tab.dart`): right under `_link()`; a 1px top-rule block, label `klLabel` + `InfoTooltip`, key `welcome-email-section`. Never inside the edit form or the Save flow.
**Section** (desktop and phone, one column): row 1 label + secondary outlined button "Preview & send" (`welcome-email-open`; after a send it reads "Resend"). Row 2 (only if `welcomeEmail != null`): `StatusChip` + one status line (`welcome-email-status`). Phone: button full width (44px), line wraps, no horizontal scroll at 320px.
**Dialog** desktop >= 840px: 4px dialog 720px wide, two columns (form 280px | preview fills), title row, sticky footer Cancel + Send (the one brown button). Phone: full-screen sheet, form on top, preview below (min 320px high), sticky footer above the safe area.
Form order: To (read only, `welcome-email-to`, ⓘ "May be whoever booked"), Language `TextSegmented` EN|ES, Title `TextSegmented` Mr|Mrs|Ms|None, Greeting name (optional text field). Any change re-requests the preview (300ms debounce, last answer wins).
OTA stay (`blocker = OTA_STAY`): no form fields except language; body = plain text letter in a read-only selectable box, `TextSegmented` "With link | No link" (03 | 04), button "Copy message"; no Send.
**States** (all keys prefix `welcome-email-`)
| State | Behaviour |
|---|---|
| loading | preview area skeleton (same size, no spinner-only); Send disabled |
| error (preview) | one line + "Retry" (`-retry`) in preview area; Send disabled |
| error (send) | dialog stays open; `role=alert` line above footer (`-send-error`); form kept; Send enabled |
| sending | Send disabled, label "Sending…", fields disabled; Cancel stays enabled but closing does not cancel the send; section chip "Sending" |
| blocked | Send disabled; callout (2px left rule, danger) with reason (`-blocker`); NO_EMAIL also lists the fix |
| not configured | Send disabled; callout with reason (`-not-configured`); preview still shown |
| sent | closes only after the server confirms; toast "Welcome email sent"; chip ok "Sent" + line |
| unconfirmed | chip pending "Unconfirmed" + line + ⓘ; dialog Send needs the resend confirm |
| link outdated | extra pending callout in section and dialog (`-link-outdated`): "Guest link changed. Resend."; resend confirm text mentions it |
| failed | chip danger "Failed" + line; button reads "Preview & send" (retry is a normal send) |
Resend (`resend: true`, status SENT or UNCONFIRMED): after Send, `showConfirmDialog` (focus on Cancel, non-destructive, confirm "Resend"), key `confirm-dialog`; only then call the API. Button states: hover wash, focus-visible 1.5px ink ring + 2px offset, active deep brown, disabled faint plus a reason in `InfoTooltip`.
**Strings** (EN | ES; ES to be approved by owner, not machine-final)
| Key | EN | ES |
|---|---|---|
| section | Welcome email | Email de bienvenida |
| open / resend | Preview & send / Resend | Vista previa y enviar / Reenviar |
| dialog title | Welcome email | Email de bienvenida |
| fields | To / Language / Title / Greeting name | Para / Idioma / Tratamiento / Nombre en el saludo |
| titles | Mr / Mrs / Ms / None | Sr. / Sra. / Srta. / Ninguno |
| status line | Sent 17 Dec, 10:32 to guest@x.com | Enviado el 17 dic, 10:32 a guest@x.com |
| chips | Sending / Sent / Failed / Unconfirmed | Enviando / Enviado / Falló / Sin confirmar |
| unconfirmed tip | Not confirmed. Check the Sent folder before resending. | Sin confirmar. Revisa Enviados antes de reenviar. |
| outdated | Guest link changed. Resend. | El enlace del huésped cambió. Reenvía. |
| blockers | Booked by an OTA. Paste it in Cloudbeds. / Stay is closed. / No guest email. | Reserva de OTA. Pégalo en Cloudbeds. / La estancia está cerrada. / Sin email del huésped. |
| not configured | Email sending is not set up. | El envío de email no está configurado. |
| send / sending | Send / Sending… | Enviar / Enviando… |
| copy / copied | Copy message / Copied | Copiar mensaje / Copiado |
| OTA letters | With link / No link | Con enlace / Sin enlace |
| resend confirm | Resend to guest@x.com? | ¿Reenviar a guest@x.com? |
| errors | Could not load the preview. Retry / Could not send. Try again. | No se pudo cargar la vista previa. Reintentar / No se pudo enviar. Intenta de nuevo. |
**Keys**: `welcome-email-section|open|status|chip|link-outdated|dialog|to|language-<en|es>|title-<mr|mrs|ms|none>|name|preview|send|cancel|retry|send-error|blocker|not-configured|ota-text|ota-letter-<03|04>|copy`.
**A11y/keys**: preview iframe `sandbox=""` (no scripts), `title` = subject, not focusable content trap; focus moves to the dialog title on open and returns to `welcome-email-open` on close; Esc closes (not while sending); Tab order form, preview, Cancel, Send; Enter in name field does not send. Status line `Semantics(liveRegion)`; chips carry text (never color alone); errors use icon plus text; contrast per DESIGN.md pairs (AA); targets 44px primary/40px secondary.

### Delta v2 (contract above wins)
- **Queue:** text tab "Welcome emails" next to the Cloudbeds "To assign" tab in Reservations, with its count. Columns:
  guest, villa, arrival, source, what is needed. A row opens the stay with the welcome dialog already open.
- **One flow:** "Create stay" in the assign panel opens the new stay with the welcome dialog.
- **Office hours:** one info line in the dialog and the queue when closed ("Outside office hours (09:00-18:00)"). Send stays enabled.
- **OTA:** the dialog shows the text (04 preselected) and "Copy message", which also marks CONTACT_REQUESTED; below it,
  "Guest's email" + "Save": after the server confirms, the dialog turns into the normal email preview.
- **Guest email** is editable in the dialog for any open stay (pencil by "To"), which also fixes NO_EMAIL.
- **"Already welcomed"** (quiet text action, confirm) marks HANDLED; the section shows it with "Undo".
- **Fixes:** Language and Title options sit side by side and wrap only when they do not fit; the letter scrolls with the wheel,
  touch and keyboard inside the preview.
