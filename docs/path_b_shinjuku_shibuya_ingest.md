# Path B follow-up — Shinjuku + Shibuya ingest

## Delivered (2026-12-06)

| Area | Parser | Listing URL(s) |
| :--- | :--- | :--- |
| Shinjuku-ku | `shinjuku_calendar.py` | `/event/calendar/calendar.php` |
| Shibuya-ku | `shibuya_events.py` | `/contents/event/calendar/` + sportsnavi list |
| Shared | `jp_dates.py` | Reiwa / まで / multi-day Japanese dates |

Also:

- `run_pilot_ingest.py` multi-source + `.env` service-role load
- GitHub Actions workflow file prepared at `.github/workflows/collector-pilot-ingest.yml`
  (cron `0 18 */3 * *` UTC). Push requires a `byki6768` token with the `workflow` scope
  (current `gh` OAuth login lacks it).

## Secrets required for live upsert / Actions

- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`
- `CRAWL_SOURCE_ID_MAP_JSON` — map of `source_key` → `crawl_sources.id`

Local: put the same keys in `services/collector/.env` (gitignored).

Example id map (public UUIDs):

```json
{
  "hachioji_shi_official_site": "51392df7-cbb4-43a5-a029-00aa5e9e52e0",
  "shinjuku_ku_official_site": "718c3240-a6f5-439b-b5cb-93f82a2dfe72",
  "shibuya_ku_official_portal": "058aa8c2-563a-449a-af0f-5eeba9c69ec1"
}
```

## Next

- Prefer Shinjuku/Shibuya Open Data CSV when stable download URLs return 200
- Geocode venues for Grade A / Route Planner eligibility
