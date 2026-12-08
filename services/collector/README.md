# Pick-N-Go Collector

Python 3.12 collection service for Pick-N-Go Japan.

Phase 2 status: offline 6-stage pipeline, `deduplicator.py`, GSI geocode
client, Gemini ADR-007 boundary, quality grades A–D.
Google News RSS remains **RESTRICTED** (robots Disallow `/rss`). Alternate
channels: Tokyo Open Data / municipal event CSV (`open_data_csv`) APPROVED;
Yahoo RSS catalogued **RESTRICTED** (ToS). Live `fetch()` requires
`permission_status=APPROVED`, `is_active=true`, and robots allow for
`PickNGoTokyoBot/1.0` (min 8.0s delay).

### Secrets (server-side only)

Copy `.env.example` → `.env` (gitignored). Put here:

- `SUPABASE_URL` + `SUPABASE_SERVICE_ROLE_KEY` (live upsert)
- `GEMINI_API_KEY` / `GEMINI_MODEL` (optional enrichment assist)
- GCS vars + `GOOGLE_APPLICATION_CREDENTIALS` (optional permitted assets)

Never put these in Flutter clients. Google News RSS needs **no** API key.

### Alternate channel discovery + Open Data ingest

```powershell
# Discover Yahoo + Tokyo Open Data (CKAN) candidates (robots probed)
.\.venv\Scripts\python.exe scripts\run_channel_discovery.py

# Materialize event-list CSV manifests + supabase/seed/04_opendata_crawl_sources.sql
.\.venv\Scripts\python.exe scripts\materialize_opendata_sources.py

# List / ingest APPROVED sources (includes opendata_sources/)
.\.venv\Scripts\python.exe scripts\run_area_ingest.py --list-only
.\.venv\Scripts\python.exe scripts\run_area_ingest.py `
  --source-id-map ..\..\tmp\source_id_map.json `
  --json-out-dir ..\..\tmp\ingest\opendata `
  --sql-out-dir ..\..\tmp\ingest\opendata
# Bulk ingest forces ENABLE_GEMINI_LIVE=false unless you pass --gemini-live.
```

### Gemini daily discovery (ADR-007 amended)

```powershell
# Seed crawl_sources row (supabase/seed/06_gemini_daily_discovery_source.sql) then:
.\.venv\Scripts\python.exe scripts\run_gemini_daily_discovery.py `
  --source-id-map ..\..\tmp\source_id_map.json `
  --json-out ..\..\tmp\ingest\gemini\daily.json
```

### Scheduled cadence (politeness policy 2026-12-08)

| Job | Workflow | Window |
| :--- | :--- | :--- |
| RSS / Atom (PR TIMES) | `collector-rss-daily.yml` | every **2 days 04:10 JST** |
| Gemini discovery | `collector-gemini-daily.yml` | every **2 days 04:10 JST** |
| HTML pilots + Open Data CSV | `collector-site-opendata.yml` | every **5 days 04:10 JST** |

Each job retries **6× / 30 min** on failure, then waits for the next window.  
Final failure emails `ALERT_EMAIL_TO` (default `byki6768@gmail.com`) when SMTP secrets are set.

Docs: `docs/gemini_daily_discovery.md`, `docs/adr/ADR-007_gemini_boundaries.md`.

Docs: `docs/google_news_robots_findings.md`, `docs/phase2_49_area_working_note.md`.

## Local setup

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
copy .env.example .env
```

If Python 3.12 is not installed yet, use 3.13 for health-check-only validation.
