"""Resize branding masters into Flutter Android / iOS / web launcher slots.

- Mobile master → Android mipmaps + iOS AppIcon
- Desktop master → Web PWA icons + favicon + apple-touch-icon
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MOBILE_SRC = Image.open(
    ROOT / "branding/icons/mobile/pickngo_tokyo_icon_mobile_1024.png"
).convert("RGBA")
DESKTOP_SRC = Image.open(
    ROOT / "branding/icons/desktop/pickngo_tokyo_icon_desktop_512.png"
).convert("RGBA")
TEAL = (15, 76, 92, 255)


def fit(src: Image.Image, size: int, pad_ratio: float = 0.0) -> Image.Image:
    if pad_ratio <= 0:
        return src.resize((size, size), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), TEAL)
    inner = int(size * (1 - pad_ratio))
    icon = src.resize((inner, inner), Image.Resampling.LANCZOS)
    off = (size - inner) // 2
    canvas.paste(icon, (off, off), icon)
    return canvas


def main() -> None:
    android = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    res = ROOT / "apps/mobile/android/app/src/main/res"
    for folder, size in android.items():
        out = res / folder / "ic_launcher.png"
        fit(MOBILE_SRC, size).save(out, "PNG")
        print(f"android {folder} {size}")

    ios_dir = ROOT / "apps/mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset"
    ios_sizes = {
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, size in ios_sizes.items():
        fit(MOBILE_SRC, size).save(ios_dir / name, "PNG")
        print(f"ios {name} {size}")

    web = ROOT / "apps/mobile/web/icons"
    web.mkdir(parents=True, exist_ok=True)
    fit(DESKTOP_SRC, 192).save(web / "Icon-192.png", "PNG")
    fit(DESKTOP_SRC, 512).save(web / "Icon-512.png", "PNG")
    fit(DESKTOP_SRC, 192, pad_ratio=0.2).save(web / "Icon-maskable-192.png", "PNG")
    fit(DESKTOP_SRC, 512, pad_ratio=0.2).save(web / "Icon-maskable-512.png", "PNG")
    # Safari "Add to Home Screen" prefers 180x180.
    fit(MOBILE_SRC, 180).save(web / "apple-touch-icon.png", "PNG")
    fit(DESKTOP_SRC, 32).save(ROOT / "apps/mobile/web/favicon.png", "PNG")
    print("web / desktop PWA icons done")


if __name__ == "__main__":
    main()
