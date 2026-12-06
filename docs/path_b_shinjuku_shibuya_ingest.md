# Path B follow-up — Shinjuku + Shibuya ingest

## Delivered (2026-12-06)

| Area | Parser | Listing URL(s) |
| :--- | :--- | :--- |
| Shinjuku-ku | `shinjuku_calendar.py` | `/event/calendar/calendar.php` |
| Shibuya-ku | `shibuya_events.py` | `/contents/event/calendar/` + sportsnavi list |
| Shared | `jp_dates.py` | Reiwa / まで / multi-day Japanese dates |

Also:

- `run_pilot_ingest.py` multi-source + `.env` service-role load
- GitHub Actions workflow `.github/workflows/collector-pilot-ingest.yml` (cron `0 18 */3 * *` UTC)

## Secrets required for live upsert / Actions

- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`
- `CRAWL_SOURCE_ID_MAP_JSON` — map of `source_key` → `crawl_sources.id`

Local: put the same keys in `services/collector/.env` (gitignored).

## Next

- Prefer Shinjuku/Shibuya Open Data CSV when stable download URLs return 200
- Geocode venues for Grade A / Route Planner eligibility
