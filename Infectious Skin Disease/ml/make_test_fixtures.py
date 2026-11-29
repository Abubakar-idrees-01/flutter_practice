"""Fixtures for the app's preprocessing test (app/test/preprocess_test.dart).

Puts 4 pictures into app/test/fixtures/ together with the exact 224x224
pixels Python's prepare_data.py makes from them, so the Dart code can prove
it prepares photos the same way as training did:
  ds1.jpg       a Dataset_1 photo (256 px JPEG)
  ds2.png       a Dataset_2 photo (224 px PNG, no resize needed)
  portrait.jpg  a 600x800 JPEG (centre-square crop)
  large.jpg     a 1200x1600 JPEG, like a phone photo (big shrink)
Run:  ./py.sh make_test_fixtures.py
"""
import json
import os

import numpy as np
from PIL import Image

from prepare_data import DATA, center_square, SIZE

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "app", "test", "fixtures")


def python_pixels(path: str) -> np.ndarray:
    img = center_square(Image.open(path).convert("RGB"))
    return np.asarray(img.resize((SIZE, SIZE), Image.Resampling.BILINEAR), dtype=np.uint8)


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    src1 = os.path.join(DATA, "Dataset_1", "Chickenpox", "ChickenPox_10.jpg")
    src2 = os.path.join(DATA, "Dataset_2", "Monkeypox", "monkeypox100.png")
    Image.open(src1).save(os.path.join(OUT, "ds1.jpg"), quality=95)
    Image.open(src2).save(os.path.join(OUT, "ds2.png"))
    base = Image.open(os.path.join(DATA, "Dataset_1", "Measles", "Measles_10.jpg")).convert("RGB")
    canvas = Image.new("RGB", (600, 800), (235, 220, 205))
    canvas.paste(base.resize((600, 600)), (0, 100))
    canvas.save(os.path.join(OUT, "portrait.jpg"), quality=92)
    canvas.resize((1200, 1600), Image.Resampling.LANCZOS).save(os.path.join(OUT, "large.jpg"), quality=92)

    expected = {}
    for name in ("ds1.jpg", "ds2.png", "portrait.jpg", "large.jpg"):
        arr = python_pixels(os.path.join(OUT, name))
        arr.tofile(os.path.join(OUT, name + ".rgb"))
        expected[name] = {"size": Image.open(os.path.join(OUT, name)).size,
                          "mean_rgb": [round(float(v), 2) for v in arr.mean((0, 1))]}
    json.dump(expected, open(os.path.join(OUT, "expected.json"), "w"), indent=1)
    print(json.dumps(expected, indent=1))


if __name__ == "__main__":
    main()
