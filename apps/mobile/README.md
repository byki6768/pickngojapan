# Pick-N-Go Tokyo — Mobile / Web (Flutter)

Package: `pickngo_tokyo`  
Default UI locale: **Japanese (`ja`)** with live EN/KO toggle.

## Phase 4 features

- Auth: Guest (nickname required), email/password scaffold
- Area picker for 49 Tokyo areas + date range (default tomorrow → +30 days)
- Event list via `get_events_within_radius` (10km)
- Participatory button placement per spec

## Run (Chrome)

```powershell
cd apps/mobile
./scripts/run_chrome.ps1
```

Or manually:

```powershell
flutter run -d chrome `
  --dart-define=SUPABASE_URL=https://tkbgiirndrzozjyhszmg.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

## Notes

- Prefer enabling **Anonymous Sign-ins** in Supabase Auth for Guest.
- Never put service-role / Gemini keys in this client.
- Route planner arrives in Phase 5.
