"""Draws MateMind's textures (no licences needed, everything is generated).

    python3 tool/make_art.py

Writes to assets/art/:
  wood_light.jpg, wood_dark.jpg     board squares for the "Walnut" board
  marble_light.jpg, marble_dark.jpg board squares for the "Marble" board
  grain.png                         fine film grain laid over backgrounds
"""
import os

import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'art')
rng = np.random.default_rng(7)


def value_noise(h, w, cells_y, cells_x):
    """Smooth noise: a coarse random grid blown up with bicubic smoothing."""
    grid = rng.random((cells_y + 3, cells_x + 3)).astype(np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8))
    big = img.resize((w + w // cells_x * 3, h + h // cells_y * 3), Image.BICUBIC)
    arr = np.asarray(big, dtype=np.float32) / 255
    oy, ox = h // cells_y, w // cells_x
    return arr[oy:oy + h, ox:ox + w]


def fractal(h, w, base_y, base_x, octaves=4):
    total = np.zeros((h, w), np.float32)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        total += value_noise(h, w, base_y * 2 ** o, base_x * 2 ** o) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def ramp(t, stops):
    """Maps 0..1 values onto a list of (position, (r, g, b)) colour stops."""
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,), np.float32)
    for (p0, c0), (p1, c1) in zip(stops, stops[1:]):
        m = (t >= p0) & (t <= p1)
        k = ((t - p0) / max(p1 - p0, 1e-6))[m][:, None]
        out[m] = np.array(c0) * (1 - k) + np.array(c1) * k
    return out


def wood(size, stops, rings=26.0, seed_shift=0.0):
    h = w = size
    y, x = np.mgrid[0:h, 0:w].astype(np.float32) / size
    warp = fractal(h, w, 2, 3, 3)  # gently bends the grain lines
    lines = np.sin((x * rings + warp * 2.2 + y * 0.6 + seed_shift) * np.pi)
    lines = (lines + 1) / 2
    lines = lines ** 6  # thin late-wood lines, wide early-wood
    fibres = fractal(h, w, 1, 160, 3)  # long fine fibres along the board
    blotch = fractal(h, w, 2, 2, 3)
    t = 0.30 * (1 - lines) + 0.40 * fibres + 0.30 * blotch
    t = (t - t.min()) / (t.max() - t.min())
    rgb = ramp(t, stops)
    # Fine pores.
    pores = rng.normal(0, 3.2, (h, w, 1)).astype(np.float32)
    rgb = np.clip(rgb + pores, 0, 255)
    img = Image.fromarray(rgb.astype(np.uint8))
    return img.filter(ImageFilter.GaussianBlur(0.4))


def marble(size, stops, veins=5.0):
    h = w = size
    y, x = np.mgrid[0:h, 0:w].astype(np.float32) / size
    turb = fractal(h, w, 3, 3, 6)
    v = np.abs(np.sin((x * 0.8 + y * 1.2) * veins + turb * 6.0))
    v = np.clip(v / 0.06, 0, 1) ** 0.8  # thin veins where the wave crosses 0
    fine = np.abs(np.sin((x * 1.3 - y * 0.7) * veins * 2.3 + turb * 11.0))
    fine = np.clip(fine / 0.03, 0, 1)
    cloud = fractal(h, w, 2, 2, 5)
    t = 0.55 * v * (0.6 + 0.4 * fine) + 0.45 * cloud
    t = (t - t.min()) / (t.max() - t.min())
    rgb = ramp(t, stops)
    rgb = np.clip(rgb + rng.normal(0, 1.6, (h, w, 1)), 0, 255)
    return Image.fromarray(rgb.astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.5))


def grain(size=256):
    """Tileable monochrome grain with transparency, used at low opacity."""
    n = rng.normal(0.5, 0.18, (size, size)).clip(0, 1)
    a = (np.abs(n - 0.5) * 2 * 255 * 0.55).astype(np.uint8)
    lum = np.where(n > 0.5, 255, 0).astype(np.uint8)
    rgba = np.dstack([lum, lum, lum, a])
    return Image.fromarray(rgba, 'RGBA')


def main():
    os.makedirs(OUT, exist_ok=True)
    maple = [
        (0.0, (196, 160, 116)),
        (0.35, (226, 196, 152)),
        (0.7, (236, 210, 170)),
        (1.0, (244, 224, 188)),
    ]
    walnut = [
        (0.0, (88, 54, 34)),
        (0.3, (126, 82, 52)),
        (0.7, (152, 104, 68)),
        (1.0, (170, 120, 80)),
    ]
    wood(768, maple, rings=18).save(f'{OUT}/wood_light.jpg', quality=86)
    wood(768, walnut, rings=22, seed_shift=0.7).save(f'{OUT}/wood_dark.jpg', quality=86)
    white_marble = [
        (0.0, (150, 156, 166)),
        (0.12, (204, 208, 214)),
        (0.4, (234, 236, 238)),
        (1.0, (246, 246, 246)),
    ]
    green_marble = [
        (0.0, (14, 44, 40)),
        (0.15, (36, 86, 76)),
        (0.5, (52, 112, 98)),
        (1.0, (66, 128, 112)),
    ]
    marble(768, white_marble).save(f'{OUT}/marble_light.jpg', quality=86)
    marble(768, green_marble, veins=4).save(f'{OUT}/marble_dark.jpg', quality=86)
    grain().save(f'{OUT}/grain.png', optimize=True)
    print('art written to', os.path.abspath(OUT))


if __name__ == '__main__':
    main()
