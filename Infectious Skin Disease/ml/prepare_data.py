"""Step 1: load every original photo into one model-ready array.

Reads Dataset_1 (256 px JPG) and Dataset_2 (224 px PNG). Dataset_Gabungan is
skipped: it is only Dataset_1 + Dataset_2 copied into one folder.
Every photo is centre-cropped to a square and resized to 224x224 RGB, exactly
like the app does with a camera photo (app/lib/services/preprocess.dart).

Output (in ml/work/, not committed):
  images_224.npy  uint8 array, shape (N, 224, 224, 3)
  meta.csv        one row per photo: rel_path, source, label, label_id
And ml/artifacts/labels.txt (one class per line, model output order).

Run:  ./py.sh prepare_data.py
"""
from __future__ import annotations

import os

import numpy as np
import pandas as pd
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "Infectious Skin Disease Dataset")
WORK = os.path.join(HERE, "work")
ART = os.path.join(HERE, "artifacts")
SIZE = 224
LABELS = ["Chickenpox", "Measles", "Monkeypox", "Normal"]
SOURCES = {"Dataset_1": "ds1", "Dataset_2": "ds2"}


def center_square(img: Image.Image) -> Image.Image:
    w, h = img.size
    s = min(w, h)
    left, top = (w - s) // 2, (h - s) // 2
    return img.crop((left, top, left + s, top + s))


def load(path: str) -> np.ndarray:
    img = center_square(Image.open(os.path.join(DATA, path)).convert("RGB"))
    img = img.resize((SIZE, SIZE), Image.Resampling.BILINEAR)
    return np.asarray(img, dtype=np.uint8)


def main() -> None:
    os.makedirs(WORK, exist_ok=True)
    os.makedirs(ART, exist_ok=True)
    rows = []
    for folder, src in SOURCES.items():
        for lab in LABELS:
            for f in sorted(os.listdir(os.path.join(DATA, folder, lab))):
                rows.append({"rel_path": f"{folder}/{lab}/{f}", "source": src, "label": lab})
    meta = pd.DataFrame(rows)
    meta["label_id"] = meta.label.map({l: i for i, l in enumerate(LABELS)})
    arr = np.stack([load(p) for p in meta.rel_path])
    np.save(os.path.join(WORK, "images_224.npy"), arr)
    meta.to_csv(os.path.join(WORK, "meta.csv"), index=False)
    with open(os.path.join(ART, "labels.txt"), "w") as f:
        f.write("\n".join(LABELS) + "\n")
    print(f"saved {arr.shape}")
    print(meta.groupby(["source", "label"]).size().unstack())


if __name__ == "__main__":
    main()
