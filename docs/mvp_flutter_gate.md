# Flutter MVP Gate (Phase 4 + live pilot data)

## User flow

1. Guest (nickname) or email login
2. Pick date range + Tokyo area (pilot chips: Shinjuku / Shibuya / Hachioji)
3. Event list via `get_events_within_radius` (10km)
4. Event detail → open official municipal URL (`url_launcher`)
5. Participatory filter + `[Plan Visit Schedule]` left of `[Go to Another City]`
6. Live ja / en / ko toggle

## Out of MVP (next)

- Full Route Planner (Phase 5)
- Google / phone auth providers
- OSM map / lodging suggestions

## Run

```powershell
cd apps/mobile
./scripts/run_chrome.ps1
```

Requires `SUPABASE_ANON_KEY` (legacy JWT anon) or publishable key in `supabase/.env`.
