# Supabase Connection Status (Phase 3+)

## Linked project

| Field | Value |
| :--- | :--- |
| Name | `pickngojapan` |
| Ref | `tkbgiirndrzozjyhszmg` |
| URL | `https://tkbgiirndrzozjyhszmg.supabase.co` |
| Org | `HS Project` (`gucipmizyflcfwonjbwn`) |
| Region | `ap-northeast-2` |
| Status | `ACTIVE_HEALTHY` |
| DB | Postgres 17 |

## Verified via MCP (2026-12-06)

- `list_projects` includes `pickngojapan`
- Publishable/anon keys stored in local `supabase/.env` (gitignored)
- **Remote schema applied** (`apply_migrations_now`)

### Applied remote state

| Object | Status |
| :--- | :--- |
| Migrations | `phase1_core_registry`, `phase2_events_and_rpc`, `phase2_pg_cron_lifecycle` |
| `tokyo_areas` | **49 rows** (23 wards + 26 cities), RLS on |
| `crawl_sources` / `crawl_logs` | created; **3 APPROVED pilots seeded** (Path B), RLS on |
| `events` / `event_sources` | created, 0 rows, RLS on |
| `app_users` / `saved_routes` | created, 0 rows, RLS on |
| RPC | `get_events_within_radius` (default 10km) |
| pg_cron | `cleanup-expired-events-3days`, `cleanup-guest-data-72hours`, `cleanup-old-crawl-logs` (active) |

## Local wiring

- Flutter default URL: `https://tkbgiirndrzozjyhszmg.supabase.co`
- Repo migrations under `supabase/migrations/`
- Seed file: `supabase/seed/01_tokyo_areas.sql` (already applied remotely)

## Path B (2026-12-06)

- Human approved Shinjuku / Shibuya / Hachioji pilots → see `docs/path_b_pilot_activation.md`
- Seed: `supabase/seed/02_pilot_crawl_sources.sql`

## Event load

- Hachioji calendar ingest (2026-12-06): **23** events — `docs/path_b_hachioji_ingest.md`
- Shinjuku + Shibuya ingest (2026-12-06): **36 + 40** events — `docs/path_b_shinjuku_shibuya_ingest.md`
- Scheduled workflow: `.github/workflows/collector-pilot-ingest.yml` (needs service-role secrets)

## Still not done

- Add `SUPABASE_SERVICE_ROLE_KEY` (+ source id map) to local `.env` and GitHub Actions secrets for unattended upsert
- Prefer Open Data CSV when Shinjuku/Shibuya download URLs stabilize
- Venue geocoding for Grade A / Route Planner
