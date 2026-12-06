# Phase 4 Gate Checklist

## Acceptance (implemented)

- [x] Flutter mobile app talks to Supabase (`tokyo_areas`, `get_events_within_radius`)
- [x] Auth screen: Guest (nickname required + 72h notice), email/password scaffold
- [x] Google / phone login: deferred messaging (config later)
- [x] `AreaPickerScreen`: date range (default tomorrow→+30d), 49 areas filter/search, AI stand-in
- [x] `EventListScreen`: all vs participatory, 10km RPC, dual action-button placement
- [x] Participatory view: `[Plan Visit Schedule]` left of `[Go to Another City]`
- [x] ja / en / ko live toggle on every screen via app bar

## Limitations

- Guest prefers anonymous auth; falls back to ephemeral email signup if anonymous is disabled
- Enable **Anonymous Sign-ins** in Supabase Auth settings for the preferred Guest path
- Google OAuth / phone OTP not fully wired (needs provider secrets)
- Route planner CTA shows Phase 5 placeholder snackbar
- ~~Event list empty~~ → pilot events loaded (Hachioji / Shinjuku / Shibuya)
- MVP polish: event detail + official URL open — see `docs/mvp_flutter_gate.md`

## Run

```powershell
cd apps/mobile
./scripts/run_chrome.ps1
```
