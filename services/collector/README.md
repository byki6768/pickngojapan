# Pick-N-Go Collector

Python 3.12 collection service for Pick-N-Go Japan.

Bootstrap status: package skeleton + health checks only.
Full connectors (`compliance.py`, `deduplicator.py`, adapters) arrive in Phase 1.

## Local setup

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
copy .env.example .env
```

If Python 3.12 is not installed yet, use 3.13 for health-check-only validation.
