# Pick-N-Go Tokyo — Mobile / Web (Flutter MVP)

Package: `pickngo_tokyo`  
Default UI locale: **Japanese (`ja`)** with live EN/KO toggle.

## MVP features

- Guest (72h notice) + email login scaffold
- Area picker for 49 Tokyo areas + pilot shortcuts (Shinjuku / Shibuya / Hachioji)
- Event list via `get_events_within_radius` (10km)
- Event detail + official page open (`url_launcher`)
- Participatory button placement per spec

## Run (Chrome)

```powershell
cd apps/mobile
./scripts/run_chrome.ps1
```

Needs `supabase/.env` with:

```
SUPABASE_URL=https://tkbgiirndrzozjyhszmg.supabase.co
SUPABASE_ANON_KEY=<legacy anon JWT or publishable key>
```

## Notes

- Prefer enabling **Anonymous Sign-ins** in Supabase Auth for Guest.
- Never put service-role / Gemini keys in this client.
- Route planner CTA is deferred to Phase 5.
