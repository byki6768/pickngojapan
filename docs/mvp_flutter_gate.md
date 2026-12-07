# Flutter MVP Gate (localhost UX)

## Approved localhost scope

1. Guest (nickname required; **full feature access**; `app_users` + pg_cron delete after **72h**) or email login
   - Requires Supabase **Anonymous sign-ins** enabled (no email fallback — avoids Auth rate limits)
2. When / Where / What (+ Leave to AI stand-in) → **Pick-N-Go**
3. Mode gate: **View all events** / **View participatory events**
4. Lists via `get_events_within_radius` (10km), start-date order
5. Button rules: `[Go to Another City]`; participatory also `[Plan Visit Schedule]` immediately left (top + bottom)
6. Route Planner: date required → Let's Go → max **5** candidates; OSM + Google Maps URL
7. Responsive HUD: **desktop / mobile portrait / mobile landscape**
8. **Japanese-first UI** (default `ja` for JP-native testing). EN/KO only via top-right **To English** / **To Korean** (日本語 to return). Official JP event titles stay canonical; translated title shown after switch, with JP subtitle on detail.

## Deferred (after localhost QA — sequential)

1. Supabase **Google login** provider + Flutter wiring
2. **Gemini API** key + Edge Function proxy (ADR-007) for Leave-to-AI
3. Phone login provider

## Run

```powershell
cd apps/mobile
./scripts/run_chrome.ps1
```

Requires `supabase/.env` with `SUPABASE_ANON_KEY` (or publishable key).
