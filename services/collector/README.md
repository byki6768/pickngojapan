# Pick-N-Go Collector

Python 3.12 collection service for Pick-N-Go Japan.

Phase 1 status: `RobotsComplianceChecker`, connector interface, and
RSS / JSON-LD / HTML adapters (fixture-first). Live fetches stay disabled
until a human sets `permission_status=APPROVED` and `is_active=true`.
`deduplicator.py` full merge logic remains Phase 2.

## Local setup

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
copy .env.example .env
```

If Python 3.12 is not installed yet, use 3.13 for health-check-only validation.
