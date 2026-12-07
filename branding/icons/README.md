# Pick-N-Go Tokyo — Install Icons

Brand vibe: deep teal (`#0F4C5C`), cream/lime bubble (`#EFFDDE`), warm yellow energy (`#F5D76E`), abstract route + pin (no mascot / no text).

## Folders

| Path | Use |
| :--- | :--- |
| `branding/icons/mobile/` | iOS / Android / mobile PWA app icon master |
| `branding/icons/desktop/` | Desktop PWA / Windows / macOS shortcut icon master |

## Files

- Mobile: `pickngo_tokyo_icon_mobile_1024.png` (+ `.jpg` master)
- Desktop: `pickngo_tokyo_icon_desktop_512.png` (+ `.jpg` master)

## Wiring

Run from repo root (requires Pillow):

```bash
python scripts/apply_brand_icons.py
```

- Mobile master → Android legacy + adaptive (`mipmap-*`, `mipmap-anydpi-v26`) + iOS `AppIcon.appiconset`
- Desktop master → `apps/mobile/web/icons/` + `favicon.png` (PWA / browser install)
- Safari home-screen also uses `apps/mobile/web/icons/apple-touch-icon.png` (from mobile master, 180px)

After regenerating Android icons, uninstall the old app then `flutter clean && flutter run` (hot reload does not update launcher icons).
