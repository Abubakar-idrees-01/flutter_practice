"""Draws the SkinSight launcher icon (no image files or licences needed).

  python3 tool/make_icon.py

White "scan" corners around a round lens with three spots on the app's teal.
Writes the legacy icons (mipmap-*/ic_launcher.png), an adaptive icon
(foreground PNGs + XML) for Android 8+, and docs/img/icon.png.
"""
import os

from PIL import Image, ImageDraw

TEAL = (14, 94, 111)
SPOT = (255, 168, 140)
HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(HERE, "..", "android", "app", "src", "main", "res")
SS = 4  # supersampling for smooth edges


def glyph(size: int, scale: float = 1.0) -> Image.Image:
    """Transparent image with the glyph centred; scale<1 adds padding."""
    S = size * SS
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = S / 2
    u = S * scale / 100  # 1 unit = 1% of the drawing area
    w, L, r = 6 * u, 18 * u, 34 * u
    for sx in (-1, 1):
        for sy in (-1, 1):
            x0, y0 = c + sx * r, c + sy * r
            d.line([(x0, y0 - sy * L), (x0, y0)], fill="white", width=int(w))
            d.line([(x0 - sx * L, y0), (x0, y0)], fill="white", width=int(w))
            d.ellipse([x0 - w / 2, y0 - w / 2, x0 + w / 2, y0 + w / 2], fill="white")
    # lens: white ring with a handle
    lr, ring = 15 * u, 4.5 * u
    lx, ly = c - 3 * u, c - 3 * u
    d.ellipse([lx - lr, ly - lr, lx + lr, ly + lr], outline="white", width=int(ring))
    hx, hy = lx + lr * 0.72, ly + lr * 0.72
    d.line([(hx, hy), (hx + 11 * u, hy + 11 * u)], fill="white", width=int(5.5 * u))
    d.ellipse([hx + 11 * u - 2.75 * u, hy + 11 * u - 2.75 * u, hx + 11 * u + 2.75 * u, hy + 11 * u + 2.75 * u],
              fill="white")
    # three spots inside the lens
    for dx, dy, sr in ((-5, -4, 3.4), (4.5, -1, 2.6), (-1, 5.5, 2.9)):
        x, y = lx + dx * u, ly + dy * u
        d.ellipse([x - sr * u, y - sr * u, x + sr * u, y + sr * u], fill=SPOT)
    return im.resize((size, size), Image.Resampling.LANCZOS)


def legacy(size: int) -> Image.Image:
    S = size * SS
    bg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(bg).rounded_rectangle([0, 0, S - 1, S - 1], radius=S * 0.22, fill=TEAL)
    bg = bg.resize((size, size), Image.Resampling.LANCZOS)
    bg.alpha_composite(glyph(size, 0.95))
    return bg


def main() -> None:
    sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for dens, px in sizes.items():
        folder = os.path.join(RES, f"mipmap-{dens}")
        os.makedirs(folder, exist_ok=True)
        legacy(px).save(os.path.join(folder, "ic_launcher.png"))
        # adaptive foreground: 108dp canvas, glyph inside the 66dp safe zone
        glyph(int(px * 108 / 48), 0.62).save(os.path.join(folder, "ic_launcher_foreground.png"))
    any_dir = os.path.join(RES, "mipmap-anydpi-v26")
    os.makedirs(any_dir, exist_ok=True)
    open(os.path.join(any_dir, "ic_launcher.xml"), "w").write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n')
    vals = os.path.join(RES, "values")
    os.makedirs(vals, exist_ok=True)
    open(os.path.join(vals, "ic_launcher_background.xml"), "w").write(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <color name="ic_launcher_background">#0E5E6F</color>\n</resources>\n')
    legacy(512).save(os.path.join(HERE, "..", "..", "docs", "img", "icon.png"))
    print("icons written")


if __name__ == "__main__":
    main()
