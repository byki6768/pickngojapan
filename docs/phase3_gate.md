# Phase 3 Gate Checklist

## Acceptance

- [x] Admin `SystemStatusScreen` scaffold (active/pending sources, crawl log list)
- [x] Admin 8-step `SourceOnboardingWizardScreen` (finish keeps PENDING)
- [x] Mobile `SystemStatusScreen` scaffold
- [x] Parser anomaly detector (`PARSER_ANOMALY` vs SUCCESS) + webhook alert stub
- [x] System status models for dashboard aggregation
- [x] Supabase URL wired in Flutter config + connection status doc
- [ ] Live Supabase MCP access to `tkbgiirndrzozjyhszmg` — **blocked (permission)**
- [x] db_files_only respected (no remote migration apply)

## Non-goals

- Auto-approving crawl sources
- Production webhook deployment
- Full admin analytics / coverage map (later polish)
