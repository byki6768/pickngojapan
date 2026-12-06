# Phase 2 Gate Checklist

## Acceptance

- [x] `events`, `event_sources`, minimal `app_users` / `saved_routes` migration files
- [x] `get_events_within_radius` RPC (default 10,000m; default window tomorrow→+30 days)
- [x] `pg_cron` lifecycle SQL (events 3-day, guest 72h, crawl_logs 30-day) — files only
- [x] `EventDeduplicator` URL-hash + Japanese title similarity + SOURCE_PRIORITY merge
- [x] Six-stage offline pipeline with quarantine + 60-day horizon filter
- [x] GSI geocoder parser + Tokyo bbox validation (fixture)
- [x] Gemini enrichment boundary (ADR-007) offline heuristics; no invented dates/coords
- [x] Quality grades A–D
- [x] No crawl source APPROVED/activated; no remote DB push

## Non-goals deferred

- Live GSI / Gemini network calls with production keys
- 60-day production data load from approved sources
- Remote `supabase db push`
