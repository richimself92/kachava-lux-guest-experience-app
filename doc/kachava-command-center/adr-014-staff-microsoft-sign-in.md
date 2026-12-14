# ADR-014: Staff sign in to the Command Center with their Kachava Microsoft account

- Status: accepted (2026-12-13, owner)
- Supersedes: the silent technical login (`ADMIN_SERVICE_EMAIL`) as the production way in.

## Context
The Command Center signed in silently as `ADMIN_SERVICE_EMAIL` (HOST_ADMIN) with no sign-in screen, so
anyone with the URL had full access, including guest data and passports. Kachava staff already have
Microsoft 365 accounts (@kachavalux.com), and the owner administers the Entra ID tenant.

## Decision
- **Firebase Authentication with the Microsoft (Entra ID) provider.** The app registration is single-tenant
  (kachavalux.com) and the Command Center passes the tenant id (`MICROSOFT_TENANT_ID`) to the popup.
- The Command Center exchanges the Firebase ID token at **`POST /admin/auth/microsoft`** for the usual staff
  token (`SecurityTokenService.issueStaffToken`). Every `/admin/*` call keeps using that bearer, and the
  guard re-reads the staff member on every call.
- **Only the roster gets in:** an active member of Settings › Staff, found by Firebase uid or by email
  (lower-case), with their own RBAC role. The uid is linked on the first sign-in. Unknown or inactive →
  403. A bad or expired token, another provider, or an email outside `STAFF_EMAIL_DOMAINS` (default
  `kachavalux.com`) → 401.
- **Email trust:** a Firebase-verified email, or the email of a `microsoft.com` sign-in in a staff domain.
  Microsoft often leaves `email_verified` unset, and the single-tenant registration already limits who
  can sign in.
- **Silent login:** off with `ADMIN_SILENT_LOGIN=false` (production, after the rollout). That rejects
  `POST /admin/auth/login` and every token it issued. Local emulators, tests and Playwright keep it
  (`ADMIN_AUTH_MODE=silent`).
- **Revoking access:** deactivate or delete the member in Settings › Staff; their next call is refused.

## Consequences
- Production needs the one-time Entra and Firebase setup, plus the staff registered **before** the
  silent login is turned off (see `deploy/README.md` › Staff sign-in).
- There are no passwords in Kachava: Microsoft 365 owns MFA and account recovery.
