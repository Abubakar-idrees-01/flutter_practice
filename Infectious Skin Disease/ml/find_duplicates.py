"""Step 2: find photos that are the same picture (or nearly), and group them.

Why: Dataset_1 and Dataset_2 were both scraped from the web and share many
photos (sometimes resized, flipped, rotated or slightly cropped). If one copy
lands in train and another in test, the test score is inflated. So we group
look-alikes and later keep each group on one side of the split.

How:
  1. Each photo -> a 960-number "fingerprint" from MobileNetV3-Large
     (ImageNet weights, no training). Also for its 7 flipped/rotated versions.
  2. Similarity of two photos = best cosine similarity over those versions.
  3. Pixel check for every pair with fingerprint similarity >= 0.85: shrink
     one photo (100%..50%) and slide it over the other in grey at 112 px,
     all 8 flips/rotations; score = best normalised cross-correlation
     (1.0 = identical). This catches crops and resizes of the same picture.
  4. Two photos are "the same picture" (linked) if
        fingerprint >= 0.95  or  pixel >= 0.85  or  (fingerprint >= 0.90 and pixel >= 0.80)
     These cut-offs were picked by looking at sheets of pairs in each score
     band (docs/EVAL_REPORT.md shows examples). They lean towards linking:
     a wrong link only makes the test a bit harder, a missed one inflates it.
  5. Groups for the split use a looser rule: linked OR fingerprint >= 0.90.
     Some copies were stretched in one sub-set and cropped in the other, and
     the pixel check misses those; at >= 0.90 they are caught. The price is
     that a few different photos of one stock-photo shoot share a group,
     which is harmless. Grouped photos form a group via union-find
     (A~B and B~C puts A, B, C together).
  6. A photo linked (strict rule) to a copy with a DIFFERENT label is a label
     conflict and is dropped (we cannot know which label is right).

Output (ml/work/): fingerprints.npy, pairs.csv (all pairs >= 0.85),
  meta.csv gets columns: group, group_size, conflict
And ml/artifacts/duplicates.json (counts for the reports).

Run:  ./py.sh find_duplicates.py
"""
from __future__ import annotations

import argparse
import json
import os

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "2")

from concurrent.futures import ProcessPoolExecutor  # noqa: E402

import keras  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
from numpy.fft import irfft2, rfft2  # noqa: E402
from PIL import Image  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(HERE, "work")
ART = os.path.join(HERE, "artifacts")


def dihedral(x: np.ndarray) -> list[np.ndarray]:
    """The 8 flips/rotations of a batch (N, H, W, 3)."""
    out = []
    for k in range(4):
        r = np.rot90(x, k, axes=(1, 2))
        out += [r, r[:, :, ::-1]]
    return out


def fingerprints(x: np.ndarray) -> np.ndarray:
    path = os.path.join(WORK, "fingerprints.npy")
    if os.path.exists(path):
        return np.load(path)
    net = keras.applications.MobileNetV3Large(
        input_shape=(224, 224, 3), include_top=False, weights="imagenet",
        pooling="avg", include_preprocessing=True)
    feats = []
    for t in dihedral(x):
        f = net.predict(np.ascontiguousarray(t).astype(np.float32), batch_size=64, verbose=0)
        feats.append(f / np.linalg.norm(f, axis=1, keepdims=True))
    emb = np.stack(feats, axis=1)  # (N, 8, 960)
    np.save(path, emb)
    return emb


# ---- "same picture" pixel check (crop/resize/flip tolerant) ----
G = 112                                # compare at 112x112 grey
SCALES = [1.0, 0.9, 0.8, 0.7, 0.6, 0.5]  # one photo may be a crop of the other
_X: np.ndarray | None = None


def _gray(a: np.ndarray, t: int = 0) -> np.ndarray:
    r = np.rot90(a, t // 2)
    if t % 2:
        r = r[:, ::-1]
    img = Image.fromarray(np.ascontiguousarray(r)).convert("L")
    return np.asarray(img.resize((G, G), Image.Resampling.BILINEAR), dtype=np.float64)


def _ncc_max(img: np.ndarray, tpl: np.ndarray) -> float:
    """Best normalised cross-correlation of tpl slid over img (1.0 = identical)."""
    H, W = img.shape
    h, w = tpl.shape
    tpl = tpl - tpl.mean()
    tn = np.sqrt((tpl**2).sum()) + 1e-9
    shape = (H + h, W + w)
    corr = irfft2(rfft2(img, shape) * np.conj(rfft2(tpl, shape)), shape)[: H - h + 1, : W - w + 1]

    def window_sum(a):
        c = np.pad(a, ((1, 0), (1, 0))).cumsum(0).cumsum(1)
        return c[h:, w:] - c[:-h, w:] - c[h:, :-w] + c[:-h, :-w]

    s, s2 = window_sum(img), window_sum(img * img)
    var = np.maximum(s2 - s * s / (h * w), 1e-9)
    return float((corr / (np.sqrt(var) * tn)).max())


def _init(path: str) -> None:
    global _X
    _X = np.load(path, mmap_mode="r")


def pixel_score(pair: tuple[int, int]) -> float:
    a, b = pair
    A = _gray(_X[a])
    best = 0.0
    for t in range(8):
        B = _gray(_X[b], t)
        for img, tpl in ((A, B), (B, A)):
            for s in SCALES:
                k = int(G * s)
                small = tpl if s == 1 else np.asarray(
                    Image.fromarray(tpl).resize((k, k), Image.Resampling.BILINEAR), dtype=np.float64)
                best = max(best, _ncc_max(img, small))
    return round(best, 4)


def is_same(sim, pixel):
    """Strict: the same picture (used for label conflicts)."""
    return (sim >= 0.95) | (pixel >= 0.85) | ((sim >= 0.90) & (pixel >= 0.80))


def same_group(sim, pixel):
    """Loose: keep together in the split (catches stretched copies)."""
    return is_same(sim, pixel) | (sim >= 0.90)


def find(parent: list[int], i: int) -> int:
    while parent[i] != i:
        parent[i] = parent[parent[i]]
        i = parent[i]
    return i


def main() -> None:
    argparse.ArgumentParser(description=__doc__).parse_args()

    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    meta = meta.drop(columns=[c for c in ("group", "group_size", "conflict") if c in meta])
    x = np.load(os.path.join(WORK, "images_224.npy"))
    emb = fingerprints(x)
    base = emb[:, 0]  # (N, 960) the photo as it is
    # sim[i, j] = max over versions t of j: cos(base_i, emb_j[t])
    sim = np.max(np.einsum("id,jtd->ijt", base, emb), axis=2)
    sim = np.maximum(sim, sim.T)
    np.fill_diagonal(sim, 0)

    i, j = np.where(np.triu(sim >= 0.85, 1))
    pairs = pd.DataFrame({"a": i, "b": j, "sim": sim[i, j].round(4)})
    pairs["a_path"] = meta.rel_path.to_numpy()[i]
    pairs["b_path"] = meta.rel_path.to_numpy()[j]
    pairs["same_label"] = meta.label.to_numpy()[i] == meta.label.to_numpy()[j]
    old = os.path.join(WORK, "pairs.csv")
    if os.path.exists(old) and "pixel" in pd.read_csv(old, nrows=1):
        cache = pd.read_csv(old).set_index(["a", "b"]).pixel
        pairs["pixel"] = [cache.get((a, b), np.nan) for a, b in zip(i, j)]
    else:
        pairs["pixel"] = np.nan
    todo = pairs.index[pairs.pixel.isna()]
    if len(todo):
        print(f"pixel check on {len(todo)} pairs ...")
        with ProcessPoolExecutor(os.cpu_count(), initializer=_init,
                                 initargs=(os.path.join(WORK, "images_224.npy"),)) as ex:
            pairs.loc[todo, "pixel"] = list(ex.map(pixel_score, zip(pairs.a[todo], pairs.b[todo]), chunksize=8))

    parent = list(range(len(meta)))
    pairs["linked"] = is_same(pairs.sim, pairs.pixel)
    pairs["grouped"] = same_group(pairs.sim, pairs.pixel)
    pairs.sort_values("sim", ascending=False).to_csv(os.path.join(WORK, "pairs.csv"), index=False)
    linked = pairs[pairs.linked]
    grouped = pairs[pairs.grouped]
    for a, b in zip(grouped.a, grouped.b):
        ra, rb = find(parent, a), find(parent, b)
        if ra != rb:
            parent[max(ra, rb)] = min(ra, rb)
    meta["group"] = [find(parent, k) for k in range(len(meta))]
    meta["group_size"] = meta.groupby("group").rel_path.transform("size")
    bad = linked[~linked.same_label]
    meta["conflict"] = meta.index.isin(np.concatenate([bad.a, bad.b]))
    meta.to_csv(os.path.join(WORK, "meta.csv"), index=False)

    g = meta.groupby("group")
    multi = g.size()[g.size() > 1]
    srcs = g.source.nunique()
    info = {
        "same_picture_rule": "fingerprint >= 0.95 or pixel >= 0.85 or (fingerprint >= 0.90 and pixel >= 0.80)",
        "group_rule": "same picture or fingerprint >= 0.90",
        "candidate_pairs": int(len(pairs)),
        "photos": int(len(meta)),
        "groups": int(meta.group.nunique()),
        "photos_with_a_copy": int(meta.group_size.gt(1).sum()),
        "groups_with_copies": int(len(multi)),
        "largest_group": int(meta.group_size.max()),
        "groups_spanning_both_subsets": int((srcs > 1).sum()),
        "same_picture_pairs": int(len(linked)),
        "grouped_pairs": int(len(grouped)),
        "same_picture_pairs_different_label": int((~linked.same_label).sum()),
        "groups_with_mixed_labels": int(g.label.nunique().gt(1).sum()),
        "conflict_photos": int(meta.conflict.sum()),
        "groups_per_class_after_drop": meta[~meta.conflict].groupby("label").group.nunique().to_dict(),
    }
    with open(os.path.join(ART, "duplicates.json"), "w") as f:
        json.dump(info, f, indent=2)
    print(json.dumps(info, indent=2))


if __name__ == "__main__":
    main()
