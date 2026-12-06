# Pick-N-Go Japan / Pick-N-Go Tokyo

Non-profit, Zero-Cost event intelligence platform for Tokyo (49 areas: 23 wards + 26 cities).

- **Pick-N-Go Japan** — shared collection, normalization, deduplication, and admin platform
- **Pick-N-Go Tokyo** — first regional Flutter app (default UI locale: Japanese, with EN/KO toggles)

## Architecture (locked)

| Layer | Stack |
| :--- | :--- |
| Mobile / Web | Flutter → Vercel (web) |
| Database / Auth | Supabase (PostgreSQL + PostGIS + pg_cron) |
| Collector | Python 3.12 (GitHub Actions cron / Cloud Run) |
| Maps | OpenStreetMap (`flutter_map`) + Google Maps URL schemes (`url_launcher`) |
| Geocoding | Japan GSI API |
| Storage | Google Cloud Storage |

See `AGENTS.md` and `docs/` for full invariants and ADRs.

## Monorepo layout

```text
apps/mobile/          Flutter end-user app
apps/admin/           Admin / source management UI
services/collector/   Python collection pipeline
source_catalog/       Municipalities, source registry, taxonomy
supabase/             Migrations, seeds, Edge Functions (project prepared separately)
tests/                Unit / integration / regression / contract + fixtures
docs/                 Approved specifications (00–08)
```

## Prerequisites

- Git
- Python **3.12** (collector target; 3.13 may work for local health checks until 3.12 is installed)
- Flutter stable (for `apps/mobile` and `apps/admin`)
- Supabase project / CLI (owner-managed)
- Node.js (optional tooling / `npx supabase`)

## Quick health check

```powershell
# From repo root — collector baseline test
cd services/collector
py -3.13 -m pip install -e ".[dev]"
py -3.13 -m pytest ../../tests/unit/test_health_check.py -q
```

## Environment

Copy placeholders only; never commit real secrets:

- `apps/mobile/.env.example`
- `apps/admin/.env.example`
- `services/collector/.env.example`
- `supabase/.env.example`

## License / non-profit note

Public good service. Collection respects `robots.txt` and human permission gates. No unauthorized image mirroring.
