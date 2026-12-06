# Path B — Pilot Activation (human APPROVED)

## Decision (2026-12-06)

Project owner approved all three Phase 0 pilots in Cursor chat (`모두 승인합니다`).

| source_key | Area | decision | crawl_mode | is_active |
| :--- | :--- | :--- | :--- | :--- |
| `shinjuku_ku_official_site` | Shinjuku-ku | APPROVED | structured_fields | true |
| `shibuya_ku_official_portal` | Shibuya-ku | APPROVED | structured_fields | true |
| `hachioji_shi_official_site` | Hachioji-shi | APPROVED | structured_fields | true |

### allowed_fields (all three)

`title`, `start_date`, `end_date`, `venue_name`, `source_url`, `summary`

- **Excluded:** `image_url` / binary image mirroring (S-009)
- **reviewed_by:** `project_owner`

## Applied artifacts

- `source_catalog/pilot_sources/*.yaml`
- `source_catalog/source_registry.yaml`
- `supabase/seed/02_pilot_crawl_sources.sql` → remote `crawl_sources`
- Live connector `fetch()` unlocked only when `APPROVED` + `is_active` + robots allow

## Limitations

- Generic HTML CSS selectors do not yet extract municipal event calendars into `events`.
- First activation verifies compliance-gated fetch + registry; municipality-specific parsers / Open Data adapters are the next slice.
