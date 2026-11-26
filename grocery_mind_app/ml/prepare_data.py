"""Step 1: turn the raw GroceryMerged photos into one clean, model-ready array.

What it does (for every ORIGINAL photo - the dataset's pre-made augmented
copies are skipped, we augment on the fly while training instead):
  1. Maps the 104 original classes to our 65 general classes (class_map.csv).
  2. Cuts off the flat grey (128,128,128) bars that Freiburg photos have.
  3. Centre-crops to a square and resizes to 224x224 - exactly what the app
     does with a camera photo (see app/lib/services/preprocess.dart).

Output (in ml/work/, not committed - it is ~1.5 GB):
  images_224.npy  uint8 array, shape (N, 224, 224, 3)
  meta.csv        one row per image: path, label, label_id, category, split...
And in ml/artifacts/: labels.txt (one class name per line, model output order).

Run:  ./py.sh prepare_data.py                        (all 65 classes)
      ./py.sh prepare_data.py --drop-source freiburg  (42 classes, MIT data only)
"""
from __future__ import annotations

import argparse
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
import pandas as pd
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "GroceryMerged")
WORK = os.path.join(HERE, "work")
ART = os.path.join(HERE, "artifacts")
SIZE = 224
GREY = 128


def trim_grey_bars(img: np.ndarray) -> np.ndarray:
    """Remove full rows/columns that are the flat letterbox grey."""
    is_grey = np.all(np.abs(img.astype(np.int16) - GREY) <= 2, axis=2)
    rows = np.where(~is_grey.all(axis=1))[0]
    cols = np.where(~is_grey.all(axis=0))[0]
    if len(rows) == 0 or len(cols) == 0:
        return img
    return img[rows[0] : rows[-1] + 1, cols[0] : cols[-1] + 1]


def center_square(img: Image.Image) -> Image.Image:
    w, h = img.size
    s = min(w, h)
    left, top = (w - s) // 2, (h - s) // 2
    return img.crop((left, top, left + s, top + s))


def load(path: str) -> np.ndarray:
    img = Image.open(os.path.join(DATA, path)).convert("RGB")
    arr = trim_grey_bars(np.asarray(img))
    img = center_square(Image.fromarray(arr))
    img = img.resize((SIZE, SIZE), Image.Resampling.BILINEAR)
    return np.asarray(img, dtype=np.uint8)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--drop-source", choices=["freiburg", "klasson"],
                    help="leave out one source dataset (e.g. freiburg before selling the app)")
    args = ap.parse_args()
    os.makedirs(WORK, exist_ok=True)
    os.makedirs(ART, exist_ok=True)

    cmap = pd.read_csv(os.path.join(HERE, "class_map.csv"))
    to_label = dict(zip(cmap.original_label, cmap.label))
    to_cat = dict(zip(cmap.label, cmap.category))

    frames = []
    for split in ("train", "val", "test"):
        df = pd.read_csv(os.path.join(DATA, f"{split}.csv"))
        if "is_aug" in df:
            df = df[df.is_aug == 0]
        df = df.assign(split=split)
        frames.append(df)
    meta = pd.concat(frames, ignore_index=True)
    if args.drop_source:
        meta = meta[meta.source != args.drop_source].reset_index(drop=True)
    meta = meta.rename(columns={"label": "original_label"})
    meta["label"] = meta.original_label.map(to_label)
    meta["category"] = meta.label.map(to_cat)
    assert meta.label.notna().all()

    # Stable class order: by category, then name. This is the model's output order.
    order = ["Fruit", "Vegetables", "Dairy & Drinks", "Pantry"]
    labels = sorted(meta.label.unique(), key=lambda l: (order.index(to_cat[l]), l))
    meta["label_id"] = meta.label.map({l: i for i, l in enumerate(labels)})

    with ProcessPoolExecutor(max_workers=os.cpu_count()) as ex:
        images = list(ex.map(load, meta.rel_path, chunksize=64))
    arr = np.stack(images)
    np.save(os.path.join(WORK, "images_224.npy"), arr)

    cols = ["rel_path", "split", "label", "label_id", "category", "original_label", "source", "orig_split"]
    meta[cols].to_csv(os.path.join(WORK, "meta.csv"), index=False)
    with open(os.path.join(ART, "labels.txt"), "w") as f:
        f.write("\n".join(labels) + "\n")

    print(f"saved {arr.shape} images, {len(labels)} classes")
    print(meta.groupby("split").size().to_dict())


if __name__ == "__main__":
    main()
