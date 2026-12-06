# Phase 1 Gate Checklist

## Acceptance

- [x] Flutter apps scaffolded: `apps/mobile` (`pickngo_tokyo`), `apps/admin` (`pickngo_admin`)
- [x] Default UI locale Japanese with EN/KO toggle wiring (bootstrap screens)
- [x] Migration file: `tokyo_areas`, `crawl_sources`, `crawl_logs` (+ RLS policies)
- [x] Seed SQL for 49 Tokyo areas generated from `municipalities.csv`
- [x] `RobotsComplianceChecker` implemented with fixture tests (403 => disallow, Crawl-delay)
- [x] Connector interface + RSS / JSON-LD / HTML adapters with sanitized fixtures
- [x] No crawl source activated (`PENDING` only); live fetch raises until approval
- [x] DB mode: **files only** (no remote `db push` in this phase)

## Explicit non-goals

- Remote Supabase migration apply
- Live pilot crawling / APPROVED activation
- Full events pipeline / deduplicator merge (Phase 2)
- Admin Source Onboarding Wizard UI (Phase 3)

## Apply later (human)

When ready:

1. Put secrets in local `supabase/.env` (never commit)
2. `supabase link` / `supabase db push`
3. Run `supabase/seed/01_tokyo_areas.sql`
