"""Step 6: sample photos for testing the app by hand.

  ./py.sh make_samples.py

Picks one random TEST photo (never used for training) for 40 different classes
- no cherry-picking: the model's answer is listed for each, right or wrong.
  samples/                      the original files + README.md table
  app/assets/samples/           15 of them, small, bundled in the app
                                ("Try a sample photo") + samples.json
"""
from __future__ import annotations

import json
import os
import shutil

import numpy as np
import pandas as pd
from PIL import Image

from train import ART, HERE, WORK

ROOT = os.path.join(HERE, "..")
RAW = os.path.join(ROOT, "GroceryMerged")
OUT = os.path.join(ROOT, "samples")
APP = os.path.join(ROOT, "app", "assets", "samples")
N, N_APP = 40, 15


def main() -> None:
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    labels = [l for l in open(os.path.join(ART, "labels.txt")).read().splitlines() if l]
    metrics = json.load(open(os.path.join(ART, "eval", "main", "metrics.json")))
    probs = np.load(os.path.join(WORK, "runs", "main", "test_probs.npy"))
    test = meta[meta.split == "test"].reset_index()  # same order as test_probs
    assert len(test) == len(probs)

    rng = np.random.default_rng(7)
    # Spread over categories: shuffle classes, then take one random photo each.
    classes = list(rng.permutation(sorted(test.label.unique())))[:N]
    rows = []
    for k, lab in enumerate(sorted(classes, key=lambda l: (test[test.label == l].category.iloc[0], l))):
        cand = test[test.label == lab]
        r = cand.iloc[int(rng.integers(len(cand)))]
        p = probs[r.name]
        top = int(p.argmax())
        ext = os.path.splitext(r.rel_path)[1]
        fname = f"{k + 1:02d}_{lab.lower().replace(' ', '_')}{ext}"
        rows.append({
            "file": fname, "true": lab, "category": r.category, "source": r.source,
            "model_says": labels[top], "confidence": round(float(p.max()), 3),
            "right": labels[top] == lab, "sure": bool(p.max() >= metrics["threshold"]),
            "raw": r.rel_path,
            "top3": [[labels[j], round(float(p[j]), 4)] for j in np.argsort(-p)[:3]],
        })

    shutil.rmtree(OUT, ignore_errors=True)
    os.makedirs(OUT)
    for r in rows:
        shutil.copy(os.path.join(RAW, r["raw"]), os.path.join(OUT, r["file"]))

    right = sum(r["right"] for r in rows)
    lines = [
        "# Sample photos for testing GroceryMind",
        "",
        f"{len(rows)} real shop photos from the **test** set — the model never saw them while "
        "learning. They were picked at random (one per class), not chosen because the model "
        "gets them right.",
        "",
        "## How to test",
        "",
        "1. Copy this folder to your phone (USB, Google Drive or WhatsApp to yourself).",
        "2. Open GroceryMind → **Choose from gallery** → pick a photo.",
        "3. Compare with the table below. Or point the camera at the photo on your laptop screen.",
        "",
        f"The model (threshold {metrics['threshold'] * 100:.0f}%) gets **{right} of {len(rows)}** right "
        "on the laptop. 'Sure' = the app answers; 'Not sure' = the app asks you to pick.",
        "",
        "| # | File | Really is | Model says | Confidence | App shows |",
        "|---|------|-----------|-----------|-----------:|-----------|",
    ]
    for i, r in enumerate(rows, 1):
        mark = "✅" if r["right"] else "❌"
        lines.append(f"| {i} | `{r['file']}` | {r['true']} | {mark} {r['model_says']} | "
                     f"{r['confidence'] * 100:.0f}% | {'answer' if r['sure'] else 'Not sure'} |")
    lines += ["", "Photos: Grocery Store Dataset (Klasson et al., MIT) and Freiburg Groceries "
              "Dataset (Jund et al., no published licence — study use only)."]
    open(os.path.join(OUT, "README.md"), "w").write("\n".join(lines) + "\n")

    # Bundled in the app: a spread of categories, max 480 px, JPEG.
    shutil.rmtree(APP, ignore_errors=True)
    os.makedirs(APP)
    by_cat = {}
    for r in rows:
        by_cat.setdefault(r["category"], []).append(r)
    chosen = []
    while len(chosen) < N_APP and any(by_cat.values()):
        for c in list(by_cat):
            if by_cat[c] and len(chosen) < N_APP:
                chosen.append(by_cat[c].pop(0))
    manifest = []
    for r in chosen:
        im = Image.open(os.path.join(RAW, r["raw"])).convert("RGB")
        im.thumbnail((480, 480))
        # PNG sources stay PNG: JPEG would blur their flat grey bars, the bars
        # would no longer be trimmed and the app would see a different picture.
        if r["raw"].lower().endswith(".png"):
            name = os.path.splitext(r["file"])[0] + ".png"
            im.save(os.path.join(APP, name), optimize=True)
        else:
            name = os.path.splitext(r["file"])[0] + ".jpg"
            im.save(os.path.join(APP, name), quality=88)
        manifest.append({"file": name, "label": r["true"], "model_top3": r["top3"]})
    json.dump(manifest, open(os.path.join(APP, "samples.json"), "w"), indent=1)
    print(f"{len(rows)} samples ({right} right), {len(manifest)} bundled in the app")


if __name__ == "__main__":
    main()
