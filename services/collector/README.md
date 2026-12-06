# Pick-N-Go Collector

Python 3.12 collection service for Pick-N-Go Japan.

Phase 2 status: offline 6-stage pipeline, `deduplicator.py`, GSI geocode
parser, Gemini ADR-007 boundary, quality grades A–D.
Live fetches stay disabled until a human sets `permission_status=APPROVED`
and `is_active=true`. Remote DB apply remains owner-managed (`db_files_only`).


## Local setup

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
copy .env.example .env
```

If Python 3.12 is not installed yet, use 3.13 for health-check-only validation.
