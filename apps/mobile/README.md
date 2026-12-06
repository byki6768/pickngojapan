# Pick-N-Go Tokyo — Mobile / Web (Flutter)

Package: `pickngo_tokyo`  
Default UI locale: **Japanese (`ja`)** with live EN/KO toggle.

## Run

```powershell
$env:Path = "C:\dev\flutter\bin;" + $env:Path
cd apps/mobile
flutter pub get
flutter test
flutter run -d chrome
```

## Notes

- Phase 1 ships scaffold + l10n bootstrap only.
- Core screens (`AuthScreen`, `AreaPickerScreen`, …) arrive in Phase 4.
- Never put `SUPABASE_SERVICE_ROLE_KEY` or `GEMINI_API_KEY` in this client.
