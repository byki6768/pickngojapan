# Supabase (owner-managed)

The live Supabase project for Pick-N-Go Japan / Tokyo is prepared by the project owner.

## Linked project (Phase 0 — URL only)

- Project URL: `https://tkbgiirndrzozjyhszmg.supabase.co`
- Do **not** commit anon keys, service-role keys, or DB passwords.
- Copy `supabase/.env.example` → `supabase/.env` locally before Phase 1 CLI work.

This folder will hold:

- `migrations/` — schema, PostGIS, RLS, `get_events_within_radius`, pg_cron jobs
- `seed/` — `tokyo_areas` (49 municipalities) and approved source seeds
- `functions/` — Edge Functions (Gemini proxy, privileged APIs)

Bootstrap does **not** create or link a remote Supabase project.

Copy `supabase/.env.example` to `supabase/.env` for local CLI values only.
Never commit real secrets.
