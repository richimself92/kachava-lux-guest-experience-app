# Kachava Lux welcome email: brief for the developer

## Files
- Templates (single source): `kachava-backend/src/modules/welcome-email/templates/`.
  - `welcome-direct.{en,es}.html`: email for direct, VPO and agency stays. Based on Carla's Letter 01.
  - `ota-letter-03.{en,es}.txt`: message for the Cloudbeds OTA channel, with the app link (default).
  - `ota-letter-04.{en,es}.txt`: the same without a link, if the OTA removes links.
- `assets/`: logo and photos, already cut to size (2x for retina). Already hosted in the `kachava-lux-store` bucket under `public/email/welcome/v1/` (public read); the templates point there. If a photo changes, upload it under a new `v2/` folder so emails already sent keep working.
- `preview/`: the email with sample data (HTML and PDF), to review. Do not send these. Rebuild them with
  `npx ts-node test/tools/welcome-email-previews.ts` in `kachava-backend/`.

## Placeholders
`{{GREETING}}`, `{{CHECK_IN_DAY}}`, `{{CHECK_IN_YEAR}}`, `{{CHECK_OUT_DAY}}`, `{{CHECK_OUT_YEAR}}`, `{{NIGHTS_TEXT}}`, `{{GUEST_APP_URL}}`.
HTML-escape every value.

Greeting rules (`{{GREETING}}`), using the guest's title from Cloudbeds when present:

| Title | English | Spanish |
|---|---|---|
| Mr. | Dear Mr. Houston | Estimado Sr. Houston |
| Mrs. / Ms. | Dear Mrs. Houston / Dear Ms. Houston | Estimada Sra. Houston |
| None | Dear John Houston | Estimado(a) John Houston |
 `{{GUEST_APP_URL}}` is the guest's personal magic link from the Kachava backend (`?guestId=<token>`), never a shared URL.

## Sending
- From: "Carla Reina · Kachava Lux" <reservations@kachavalux.com>, so guest replies reach the reservations inbox.
- Mechanism: Microsoft Graph `Mail.Send` application permission, limited to that one mailbox (Exchange application access policy / RBAC for Applications). No mailbox password or full access is needed. Store the client secret in Secret Manager.
- SPF, DKIM and DMARC for the sending domain must pass before go-live.
- Send once per reservation (record the time it was sent), skip cancelled reservations, and send in English or Spanish by the guest's language.
- Subject: "A personal welcome to Kachava Lux" / "Una bienvenida personal a Kachava Lux".

## Before go-live
1. Test one real Booking.com and one real Expedia reservation: does the Cloudbeds message keep the link?
2. Check whether the OTA relay address stored in Cloudbeds (e.g. @guest.booking.com) delivers the HTML email.
3. Send test emails to Gmail, Outlook (desktop and web) and iPhone Mail.
