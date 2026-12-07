# Phase 5 Gate — Route Planner & Hybrid Map

## Implemented

- [x] `RoutePlannerScreen` from `[Plan Visit Schedule]`
- [x] Date range required before / for `Let's Go`
- [x] Interest + transport with “leave to AI”
- [x] Max **5** theme candidates (deterministic profiles, ADR-007 — no invented fees/durations)
- [x] OSM map via `flutter_map` + `© OpenStreetMap contributors`
- [x] Hybrid candidate view: **left** ordered stops (arrows + official URLs) / **right** OSM numbered markers + connector polyline
- [x] Google Maps directions via `url_launcher` URL scheme (no Routes API overlay on OSM)
- [x] Lodging **guide** only (no live inventory/prices)
- [x] Pilot events backfilled with `tokyo_areas` centroids for provisional map/route points

## Limitations

- Venue-level GSI geocode still preferred over area centroids
- Gemini theme assist not required for this slice (deterministic ranking)
- `saved_routes` persistence UI not wired yet

## Run

```powershell
cd apps/mobile
./scripts/run_chrome.ps1
```
