# Pick-N-Go Tokyo — Mobile / Web (Flutter)

Bootstrap placeholder. Flutter SDK was still installing / not on PATH during Phase 0
(`flutter_installing`). Re-run scaffolding when `flutter --version` succeeds.

When Flutter stable is available:

```powershell
# From apps/mobile (after flutter create . --project-name pickngo_tokyo --org com.pickngo.tokyo)
flutter pub get
flutter run -d chrome
```

## Planned layout

```text
lib/
  models/
  screens/     # AuthScreen, AreaPickerScreen, EventListScreen, RoutePlannerScreen, SystemStatusScreen
  services/
  widgets/
  theme/app_tokens.dart
assets/l10n/
  ja.json      # default locale
  en.json
  ko.json
```

Default UI locale: **Japanese (`ja`)** with real-time EN/KO toggles on every screen.
Maps: `flutter_map` (OSM) + `url_launcher` Google Maps URL schemes.
