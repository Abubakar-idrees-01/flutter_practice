"""Cuts the rendered app icon into Android launcher sizes.

    flutter test tool/make_icon_test.dart   # draws build/icon/*.png
    python3 tool/make_icon.py               # writes the mipmaps

Writes ic_launcher.png (rounded square, older phones), the adaptive icon
layers ic_launcher_foreground/background.png (Android 8+), and a 512 px
store icon in store/.
"""
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), '..')
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
SRC = os.path.join(ROOT, 'build', 'icon')

LEGACY = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
ADAPTIVE = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}


def rounded(img, size, radius=0.2):
    img = img.resize((size, size), Image.LANCZOS)
    mask = Image.new('L', (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size * 4 - 1, size * 4 - 1), radius=int(size * 4 * radius), fill=255)
    mask = mask.resize((size, size), Image.LANCZOS)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out


def main():
    full = Image.open(os.path.join(SRC, 'icon_1024.png')).convert('RGBA')
    fore = Image.open(os.path.join(SRC, 'foreground_1024.png')).convert('RGBA')
    back = Image.open(os.path.join(SRC, 'background_1024.png')).convert('RGBA')
    for dpi, size in LEGACY.items():
        folder = os.path.join(RES, f'mipmap-{dpi}')
        os.makedirs(folder, exist_ok=True)
        rounded(full, size).save(os.path.join(folder, 'ic_launcher.png'), optimize=True)
    for dpi, size in ADAPTIVE.items():
        folder = os.path.join(RES, f'mipmap-{dpi}')
        fore.resize((size, size), Image.LANCZOS).save(
            os.path.join(folder, 'ic_launcher_foreground.png'), optimize=True)
        back.convert('RGB').resize((size, size), Image.LANCZOS).save(
            os.path.join(folder, 'ic_launcher_background.png'), optimize=True)
    store = os.path.join(ROOT, 'store')
    os.makedirs(store, exist_ok=True)
    full.convert('RGB').resize((512, 512), Image.LANCZOS).save(os.path.join(store, 'play_icon_512.png'))
    print('icons written')


if __name__ == '__main__':
    main()
