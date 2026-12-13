# Master Branding Provisioner and photo bank

`kachava-backend/src/provisioning/` loads the master branding of Kachava Lux into a database through the
same services as the Command Center (so the admin rules validate every write): the 8 villas, the guest
experience settings (EN + ES), the full service catalog, the guest Home content (including the welcome
modal) and the photography. It is **idempotent** (a second run changes nothing) and a **dry run by default**.

## Commands

```bash
cd kachava-backend
npm run provision:branding:local -- --dry-run   # report only, against the run-local.sh emulators
npm run provision:branding:local -- --apply     # write to the local emulators (Firestore :8085, Storage :9199)
npm run provision:branding -- --project <id> [--apply] [--prestocking <json>] [--photos <dir> | --no-photos] [--allow-production]
```

- Production writes also need `--allow-production`, which only the owner may approve (AGENTS.md §3).
- Unknown arguments fail; `--photos` without a folder fails instead of swallowing the next flag.

## What it provisions

| Block | Source | Rules |
|---|---|---|
| Villas | `branding/villas.data.ts` | The 8 official villas as in Cloudbeds (2026-12): Villa 101–102 **Villa K’uhul — Divine**, 103–106 **Villa Náay — Dream**, 107–108 **Villa Ka’an — Heaven** (`OFFICIAL_VILLAS` in `domain/villas/villa-policy.ts`; all 3 bedrooms, 6 adults + 2 under 3). Existing villas are matched **by name** (`Villa 101`, any spacing/case); their category and policy fields are brought to the official values (the old Ka’an VIP / Náay VIP categories are retired; stays keep their own copies). Names, statuses and the Cloudbeds room stay as staff set them. Unknown villas are reported as conflicts, never guessed. **Wi-Fi** is never in the source: pass `--wifi <json>` or keep `.local-data/villa-wifi.json` (gitignored) `{ "Villa 101": { "ssid": "…", "password": "…" } }`; without it the Wi-Fi is left as it is. |
| Settings | `branding/settings.data.ts` | Check-in 15:00 / out 11:00, America/Cancun, CUN + TQO, stay policies (5% service fee), release waiver, guest Home content, contacts and socials (Instagram, Facebook; TikTok/Spotify pending), and the welcome modal. |
| Catalog | `branding/services.*.ts` | Transportation, In-villa, Dining, Wellness (incl. the boutique gym and the gym opening request, routed to the Resort Host / CONCIERGE), Experiences. New services start DISABLED; whale shark stays DISABLED until confirmed. |
| Items | catalog data + `doc/catalog/prestocking-2027.json` | Matched by SKU (items created before SKUs match by name and take the SKU). |
| Photos | `branding/photos.data.ts` + the local bank | See below. |

## Photo bank

- The bank lives at the repo root in `Kachava_lux_photo_bank_organized/` (gitignored, read from disk; `--photos <dir>` points elsewhere, `--no-photos` skips it). The curated selection (cover + gallery per service, villa hero) with EN/ES alt text is `branding/photos.data.ts`.
- Each photo is uploaded through the same signed URLs as the Command Center to a deterministic path `catalog/branding/<folder>/<file>`; bank names with spaces or parentheses are made storage-safe (`A (1).jpg` → `A-1.jpg`). Same file, same path: re-runs upload nothing.
- **Staff photos always win**: a service or villa with a cover uploaded by staff is reported as `kept`. Only the provisioner's own photos and the `catalog/services/demo-*` placeholders are (re)placed.
- A DISABLED service that gets its **first** cover from the bank is activated (reported as `activated`); services kept disabled on purpose (whale shark) or disabled by staff after they had a cover are not touched.
- Missing or unusable files (not found, not a file, > 5 MB, not JPEG/PNG/WebP) are reported as `problems` and left out; the rest of the run continues. An upload failure stops the run before that service is written; a re-run recovers.
- Every photo is stored with `usageRightsConfirmed: false` until the owner confirms the rights. The Tulum ruins are Unsplash-licensed stock (credits in `services/maya-ruins/CREDITS.md` inside the bank).

## Welcome modal slides

`portalContent.welcomeModal.slides` point at services by provisioning key (`airport-luxury`, `yacht`,
`golf`, `massage-relaxing`, `breakfast`, `fire-and-gather`). `branding-portal-refs.ts` swaps each key for
the service id and its cover. **A slide whose service has no cover is hidden** (no stand-in photos) and
listed in the report under `welcomeModal.hidden`; Home featured slides keep their bundled image instead.

## Report

`--dry-run` and `--apply` print one JSON report: `villas` (created / updated / conflicts / missing),
`settings.changed`, `services` (created / updated / conflicts / disabledUntilCover / untouched), `items`,
`photos` (uploaded / assigned / kept / activated / problems) and `welcomeModal` (shown / hidden).

## Cloudbeds date changes

When Cloudbeds changes the night count of a linked stay, the sync rebuilds its per-night package
entitlements and keeps what was already used (a VPO stay extended from 4 to 6 nights gets 6 breakfasts).
