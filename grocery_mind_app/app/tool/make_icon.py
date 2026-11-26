"""Draws the GroceryMind launcher icon (no image files or licences needed).

  python3 tool/make_icon.py

A white leafy fruit inside "scan" corners on the app's green. Writes the
legacy icons (mipmap-*/ic_launcher.png) and an adaptive icon
(foreground PNGs + XML) for Android 8+.
"""
import os
from PIL import Image, ImageDraw

GREEN = (30, 107, 74)
LEAF = (163, 214, 120)
HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(HERE, "..", "android", "app", "src", "main", "res")
SS = 4  # supersampling for smooth edges


def glyph(size: int, scale: float = 1.0) -> Image.Image:
    """Transparent image with the white glyph centred; scale<1 adds padding."""
    S = size * SS
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = S / 2
    u = S * scale / 100  # 1 unit = 1% of the drawing area
    # scan corners
    w, L, r = 6 * u, 18 * u, 34 * u
    for sx in (-1, 1):
        for sy in (-1, 1):
            x0, y0 = c + sx * r, c + sy * r
            d.line([(x0, y0 - sy * L), (x0, y0)], fill="white", width=int(w))
            d.line([(x0 - sx * L, y0), (x0, y0)], fill="white", width=int(w))
            d.ellipse([x0 - w / 2, y0 - w / 2, x0 + w / 2, y0 + w / 2], fill="white")
    # fruit body: one smooth outline (round, dimple at top and a small one at the bottom)
    import math
    fr = 15 * u
    pts = []
    for k in range(360):
        t = math.radians(k) - math.pi  # -pi..pi, 0 = top
        r = 1.0 - 0.22 * math.exp(-((t / 0.32) ** 2)) - 0.05 * math.exp(-(((abs(t) - math.pi) / 0.35) ** 2))
        pts.append((c + 1.28 * fr * r * math.sin(t), c + 0.3 * fr - 1.12 * fr * r * math.cos(t)))
    d.polygon(pts, fill="white")
    # stem
    d.line([(c - 0.02 * fr, c - 0.5 * fr), (c + 0.22 * fr, c - 1.3 * fr)], fill="white", width=int(2.6 * u))
    # leaf: an ellipse drawn on its own layer, tilted
    lw, lh = int(1.15 * fr), int(0.55 * fr)
    leaf = Image.new("RGBA", (lw * 2, lw * 2), (0, 0, 0, 0))
    ImageDraw.Draw(leaf).ellipse([lw - lw // 2, lw - lh // 2, lw + lw // 2, lw + lh // 2], fill=LEAF)
    leaf = leaf.rotate(28, resample=Image.Resampling.BICUBIC)
    im.alpha_composite(leaf, (int(c + 0.74 * fr - lw), int(c - 1.27 * fr - lw)))
    return im.resize((size, size), Image.Resampling.LANCZOS)


def legacy(size: int) -> Image.Image:
    S = size * SS
    bg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(bg).rounded_rectangle([0, 0, S - 1, S - 1], radius=S * 0.22, fill=GREEN)
    bg = bg.resize((size, size), Image.Resampling.LANCZOS)
    bg.alpha_composite(glyph(size, 0.95))
    return bg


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
open(os.path.join(vals, "ic_launcher_background.xml"), "w").write(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
    '    <color name="ic_launcher_background">#1E6B4A</color>\n</resources>\n')
legacy(512).save(os.path.join(HERE, "..", "..", "docs", "img", "icon.png"))
print("icons written")
