"""Resize branding masters into Flutter Android / iOS / web launcher slots.

- Mobile master → Android mipmaps (+ adaptive) + iOS AppIcon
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
TEAL_RGB = (15, 76, 92)
TEAL = (*TEAL_RGB, 255)


def on_teal(src: Image.Image, size: int) -> Image.Image:
    """Full-bleed opaque square (Android applies its own mask)."""
    canvas = Image.new("RGBA", (size, size), TEAL)
    icon = src.resize((size, size), Image.Resampling.LANCZOS)
    canvas.paste(icon, (0, 0), icon)
    return canvas.convert("RGB").convert("RGBA")


def adaptive_foreground(src: Image.Image, size: int) -> Image.Image:
    """Foreground layer with ~66% safe zone for adaptive icons."""
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    inner = int(size * 0.66)
    icon = src.resize((inner, inner), Image.Resampling.LANCZOS)
    # Flatten rounded-corner transparency onto teal before placing.
    flat = Image.new("RGBA", (inner, inner), TEAL)
    flat.paste(icon, (0, 0), icon)
    off = (size - inner) // 2
    canvas.paste(flat, (off, off), flat)
    return canvas


def fit(src: Image.Image, size: int, pad_ratio: float = 0.0) -> Image.Image:
    if pad_ratio <= 0:
        return on_teal(src, size)
    canvas = Image.new("RGBA", (size, size), TEAL)
    inner = int(size * (1 - pad_ratio))
    icon = src.resize((inner, inner), Image.Resampling.LANCZOS)
    flat = Image.new("RGBA", (inner, inner), TEAL)
    flat.paste(icon, (0, 0), icon)
    off = (size - inner) // 2
    canvas.paste(flat, (off, off), flat)
    return canvas


def write_text(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    print(f"wrote {path.relative_to(ROOT)}")


def main() -> None:
    res = ROOT / "apps/mobile/android/app/src/main/res"

    android_legacy = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    # Adaptive foreground densities (108dp canvas @ each density).
    android_fg = {
        "mipmap-mdpi": 108,
        "mipmap-hdpi": 162,
        "mipmap-xhdpi": 216,
        "mipmap-xxhdpi": 324,
        "mipmap-xxxhdpi": 432,
    }

    for folder, size in android_legacy.items():
        legacy = on_teal(MOBILE_SRC, size)
        (res / folder / "ic_launcher.png").parent.mkdir(parents=True, exist_ok=True)
        legacy.save(res / folder / "ic_launcher.png", "PNG")
        # Pre-26 roundIcon fallback (same art; launcher applies round mask).
        legacy.save(res / folder / "ic_launcher_round.png", "PNG")
        print(f"android legacy {folder} {size}")

    for folder, size in android_fg.items():
        out = res / folder / "ic_launcher_foreground.png"
        adaptive_foreground(MOBILE_SRC, size).save(out, "PNG")
        print(f"android fg {folder} {size}")

    write_text(
        res / "values" / "colors.xml",
        """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#0F4C5C</color>
</resources>
""",
    )

    adaptive_xml = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
"""
    anydpi = res / "mipmap-anydpi-v26"
    write_text(anydpi / "ic_launcher.xml", adaptive_xml)
    write_text(anydpi / "ic_launcher_round.xml", adaptive_xml)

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
        on_teal(MOBILE_SRC, size).save(ios_dir / name, "PNG")
        print(f"ios {name} {size}")

    web = ROOT / "apps/mobile/web/icons"
    web.mkdir(parents=True, exist_ok=True)
    fit(DESKTOP_SRC, 192).save(web / "Icon-192.png", "PNG")
    fit(DESKTOP_SRC, 512).save(web / "Icon-512.png", "PNG")
    fit(DESKTOP_SRC, 192, pad_ratio=0.2).save(web / "Icon-maskable-192.png", "PNG")
    fit(DESKTOP_SRC, 512, pad_ratio=0.2).save(web / "Icon-maskable-512.png", "PNG")
    on_teal(MOBILE_SRC, 180).save(web / "apple-touch-icon.png", "PNG")
    fit(DESKTOP_SRC, 32).save(ROOT / "apps/mobile/web/favicon.png", "PNG")
    print("web / desktop PWA icons done")


if __name__ == "__main__":
    main()
