# Phase 2 — 49-area collection working note

## Baseline (2026-12-07, project `tkbgiirndrzozjyhszmg`)

| Metric | Value |
| :--- | :--- |
| `tokyo_areas` | 49 |
| APPROVED active `crawl_sources` | 3 HTML pilots |
| `events` by area | Shinjuku-ku 36, Shibuya-ku 40, Hachioji-shi 23 (~99 total) |
| Areas with events | 3 / 49 |

## Secrets placement

| Secret | Location |
| :--- | :--- |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` | `services/collector/.env` (required for upsert) |
| `GEMINI_API_KEY`, `GEMINI_MODEL` | `services/collector/.env` (+ optional `supabase/.env` for Edge later) |
| GCS bucket + `GOOGLE_APPLICATION_CREDENTIALS` | `services/collector/.env` + JSON **outside** git |
| Google News RSS | **No API key** — URLs in PENDING manifests / `crawl_sources` |

Do **not** put service-role / Gemini / GCS keys in Flutter clients or commit them.

## Catalog artifacts (this slice)

- `source_catalog/rss_sources/*.yaml` — 49 Google News + 1 PR TIMES, all **PENDING**
- `supabase/seed/03_tokyo49_rss_crawl_sources.sql`
- `scripts/generate_tokyo49_rss_sources.py`
- `scripts/run_area_ingest.py` — APPROVED+active html/rss runner with optional GSI

## Activation

RSS remains **PENDING** until human approval. See `docs/path_b_tokyo49_rss_activation.md`.

## Ingest verification (2026-12-07)

Command:

```powershell
cd services/collector
.\.venv\Scripts\python.exe scripts\run_area_ingest.py `
  --source-id-map ..\..\tmp\source_id_map.json `
  --json-out-dir ..\..\tmp\ingest `
  --sql-out-dir ..\..\tmp\ingest
```

| Source | Pages | Canonical |
| :--- | ---: | ---: |
| hachioji_shi_official_site | 1 | 20 |
| shibuya_ku_official_portal | 2 | 40 |
| shinjuku_ku_official_site | 1 | 36 |

- Live PostgREST upsert skipped (no `SUPABASE_SERVICE_ROLE_KEY` in local env); SQL applied via Supabase MCP.
- GSI path is wired (`ENABLE_GSI_GEOCODE=true`); municipal pilots often already have dates without needing GSI for validation.
- Areas still without events: **46 / 49** until RSS APPROVED + ingest.

### Local follow-up for the human

1. Create `services/collector/.env` from `.env.example`.
2. Add `SUPABASE_SERVICE_ROLE_KEY` (Dashboard → Project Settings → API).
3. Optionally add `GEMINI_API_KEY` / GCS credentials.
4. Reply to approve PENDING RSS (`docs/path_b_tokyo49_rss_activation.md`).
