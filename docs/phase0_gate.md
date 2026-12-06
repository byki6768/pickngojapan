# Phase 0 Gate Checklist

## Acceptance

- [x] Tokyo municipalities catalog: 49 unique codes, 23 wards + 26 cities, bbox checks (tests)
- [x] Pilot YAMLs for Shinjuku / Shibuya / Hachioji with `PENDING` + `is_active: false`
- [x] robots.txt + ToS/copyright URL summaries + unanswered legal questions documented
- [x] S-003 cadence recorded (RSS daily / site 3-day)
- [x] Supabase project URL recorded only (no secrets in git)
- [x] No crawl source activated / no APPROVED status set by agent
- [ ] Flutter `apps/mobile` + `apps/admin` project scaffold — **deferred** (SDK installing)
- [x] Unit tests green on Python 3.13

## Explicit non-goals completed-as-skipped

- Remote Supabase migration push
- Collector live fetches beyond public robots/policy HEAD/GET for research notes
- Production deploy

## Sign-off

| Role | Name | Date | Result |
| :--- | :--- | :--- | :--- |
| Implementation agent | Cursor agent | 2026-12-06 | Implementation complete; human legal review pending |
| Human owner | _pending_ | | Approve Phase 0 → allow Phase 1 plan |
