# ADR-016: Staff send the guest welcome email through Microsoft Graph

- Status: accepted (2026-12-17, owner)

## Context
Every guest should get Carla's welcome with their personal app link. The link exists only after staff
assign a villa, and Cloudbeds gives us neither the guest's language nor their title. OTA guests hide their
real address behind a relay. Kachava's mail already runs on Microsoft 365.

## Decision
- **Staff send it.** The reservation shows a preview and a Send button; nothing is sent on its own.
- **Sender:** `reservations@kachavalux.com`, through Graph `sendMail` with an application permission scoped
  to that one mailbox (Exchange RBAC for Applications). The app is separate from the staff sign-in app.
- **OTA guests are asked for their contact details first:** staff copy a text without a link and paste it in
  Cloudbeds. Once the guest answers, staff type the real email (the sync never overwrites it) and send the
  normal welcome.
- **Approval queue:** the sync runs hourly, staff get a notice, and "Welcome emails" lists what is pending.
  Outside office hours (09:00-18:00, editable) staff are warned, not blocked.
- **One email per click.** The stay is claimed in a transaction before calling Microsoft. Resending needs an
  explicit confirmation. Sending is never retried automatically.
- **Honest status** in `StayRecord.welcomeEmail`: `SENT` only when Microsoft accepts the email, `FAILED` when
  it refuses it, `UNCONFIRMED` when no answer came. A regenerated guest link marks the email as outdated.
- **Privacy:** the record is staff-only (ADR-007), and neither errors nor logs carry the address or the link.
- **One template per language**, without promising complimentary breakfast, which Direct Standard stays do
  not include (ADR-015).

## Consequences
- "Accepted" is not "delivered": bounces arrive at the reservations mailbox.
- The client secret expires and must be renewed. Without settings the feature is off and the rest works.
- Automatic sending or sending through the Cloudbeds API would be a new decision.
