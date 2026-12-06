# Path B follow-up — Hachioji calendar ingest

## Delivered (2026-12-06)

- Deterministic parser: `pickngo_collector.connectors.hachioji_calendar`
- Fixture Source Replay: `tests/fixtures/html/hachioji_event_calendar_sample.html`
- CLI: `services/collector/scripts/run_pilot_ingest.py`
- Store helper: `pickngo_collector.store.supabase_events` (service-role PostgREST when configured)
- Remote load: **23** `Hachioji-shi` events upserted into `public.events` (no images)

## Run

```powershell
cd services/collector
.\.venv\Scripts\python.exe scripts\run_pilot_ingest.py `
  --source-key hachioji_shi_official_site `
  --source-id <crawl_sources.id> `
  --json-out ..\..\tmp\hachioji_events.json
```

With `SUPABASE_SERVICE_ROLE_KEY` in the environment, the same script upserts via PostgREST.
Without it, use `--sql-out` and apply SQL with owner tooling / MCP.

## Next

- Shinjuku / Shibuya parsers or Open Data adapters
- Wire service-role locally for unattended upsert
- Schedule GitHub Actions crawl (3-day site cadence)
