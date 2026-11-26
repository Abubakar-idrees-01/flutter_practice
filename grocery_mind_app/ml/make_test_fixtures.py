"""Fixtures for the app's preprocessing test (app/test/preprocess_test.dart).

Copies 3 raw photos (square JPEG, portrait JPEG, Freiburg PNG with grey bars)
into app/test/fixtures/ with the exact 224x224 result Python's prepare_data.py
makes, so the Dart code can prove it prepares photos the same way.
Run with any Python that has numpy + Pillow:  python3 make_test_fixtures.py
"""
import json, os, shutil
import numpy as np
from PIL import Image
from prepare_data import DATA, load

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "app", "test", "fixtures")
PICKS = {
    "square.jpg": "test/Banana/Banana_00001.jpg",
    "portrait.jpg": None,   # first 348x464 test photo
    "bars.png": None,       # first Freiburg test photo with grey side bars
}
import glob
for f in sorted(glob.glob(os.path.join(DATA, "test", "*", "*.jpg"))):
    if Image.open(f).size == (348, 464):
        PICKS["portrait.jpg"] = os.path.relpath(f, DATA); break
for f in sorted(glob.glob(os.path.join(DATA, "test", "*", "*.png"))):
    a = np.asarray(Image.open(f).convert("RGB"))
    if (a[:, 0] == 128).all():
        PICKS["bars.png"] = os.path.relpath(f, DATA); break

os.makedirs(OUT, exist_ok=True)
expected = {}
for name, rel in PICKS.items():
    shutil.copy(os.path.join(DATA, rel), os.path.join(OUT, name))
    arr = load(rel).astype(np.float32)
    np.asarray(arr, dtype=np.uint8).tofile(os.path.join(OUT, name + ".rgb"))
    expected[name] = {"source": rel, "mean": [round(float(v), 3) for v in arr.mean((0, 1))]}
json.dump(expected, open(os.path.join(OUT, "expected.json"), "w"), indent=1)
print(json.dumps(expected, indent=1))
