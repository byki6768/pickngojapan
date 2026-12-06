# Pick-N-Go Collector

Python 3.12 collection service for Pick-N-Go Japan.

Phase 2 status: offline 6-stage pipeline, `deduplicator.py`, GSI geocode
parser, Gemini ADR-007 boundary, quality grades A–D.
Live `fetch()` requires `permission_status=APPROVED`, `is_active=true`, and a
robots.txt allow for `PickNGoTokyoBot/1.0` (min 1.5s delay). Pilots were
human-approved 2026-12-06 — see `docs/path_b_pilot_activation.md`.

### Hachioji ingest

```powershell
.\.venv\Scripts\python.exe scripts\run_pilot_ingest.py `
  --source-key hachioji_shi_official_site `
  --source-id <crawl_sources.id>
```

Requires `SUPABASE_SERVICE_ROLE_KEY` for live upsert; otherwise use `--sql-out`.
Details: `docs/path_b_hachioji_ingest.md`.


## Local setup

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
copy .env.example .env
```

If Python 3.12 is not installed yet, use 3.13 for health-check-only validation.
