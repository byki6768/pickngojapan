# Gemini daily discovery (ADR-007 amended)

## Purpose

Once per day, server-side Gemini (optional Google Search grounding) proposes Tokyo-49 events for the next 60 days and upserts them so the app has enough content when Open Data / pilots are thin.

## I/O schema

JSON Schema: `services/collector/src/pickngo_collector/schemas/gemini_daily_events.schema.json`

| Field | Required | Notes |
| :--- | :--- | :--- |
| `title_ja` | yes | Canonical Japanese title |
| `start_date` | yes | `YYYY-MM-DD` |
| `end_date` | no | Defaults to start |
| `tokyo_area_code` | yes | `tokyo_areas.code` |
| `source_url` | no | Official URL; else stable `https://pickngo.internal/gemini-discovery/{hash}` |
| `summary_ja`, `venue_name_ja`, `address_ja`, `category_id`, `is_participatory`, `confidence` | no | Soft fields |

## Priority (factual win order)

1. Pilot HTML (`priority` 100)  
2. Metro / municipal Open Data CSV (`95`)  
3. PR TIMES RSS (`85`)  
4. **Gemini daily** (`20`) — skipped when title+date overlap with higher-priority rows  

## Cost caps (env)

| Variable | Default |
| :--- | :--- |
| `GEMINI_DISCOVERY_ENABLED` | `true` |
| `GEMINI_DISCOVERY_USE_GROUNDING` | `true` |
| `GEMINI_DISCOVERY_MAX_PROMPTS_PER_DAY` | `2` |
| `GEMINI_DISCOVERY_MAX_GROUNDED_PROMPTS_PER_DAY` | `2` |
| `GEMINI_DISCOVERY_MAX_EVENTS_PER_RUN` | `200` |

Grounding stays within free RPD headroom when capped at 2 prompts/day.

## Cron

`.github/workflows/collector-gemini-daily.yml` — `10 19 */2 * *` (every 2 days, 04:10 JST) + `workflow_dispatch`.  
On failure: retry every 30 minutes up to 6 attempts, then wait for the next every-2-days 04:10 JST window.

Secrets: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `GEMINI_API_KEY`.

## Local run

```powershell
cd services/collector
.\.venv\Scripts\python.exe scripts\run_gemini_daily_discovery.py `
  --source-id-map ..\..\tmp\source_id_map.json `
  --json-out ..\..\tmp\ingest\gemini\daily.json
```
