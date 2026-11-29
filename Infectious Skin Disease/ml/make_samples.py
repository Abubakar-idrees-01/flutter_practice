"""Step 7: sample pictures for testing the app by hand.

  ./py.sh make_samples.py      (after evaluate.py --summary)

Picks 5 random TEST pictures per class from fold0 - the app's model never saw
them or any copy of them. No cherry-picking: the model's answer is listed for
each, right or wrong.
  samples/              the 20 files + README.md table
  app/assets/samples/   12 of them (3 per class), max 480 px, + samples.json
"""
from __future__ import annotations

import json
import os
import shutil

import numpy as np
import pandas as pd
from PIL import Image

from evaluate import OUT as EVAL, WORK, apply_temperature, labels
from prepare_data import DATA

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
OUT = os.path.join(ROOT, "samples")
APP = os.path.join(ROOT, "app", "assets", "samples")
PER_CLASS, PER_CLASS_APP = 5, 3


def main() -> None:
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    L = labels()
    metrics = json.load(open(os.path.join(EVAL, "metrics.json")))
    run = os.path.join(WORK, "runs", "fold0")
    idx = np.load(os.path.join(run, "test_idx.npy"))
    probs = apply_temperature(np.load(os.path.join(run, "test_probs.npy")), metrics["temperature"])
    thr = metrics["threshold"]

    rng = np.random.default_rng(7)
    rows = []
    for lab in L:
        pos = [k for k, i in enumerate(idx) if meta.label[i] == lab]
        for n, k in enumerate(rng.choice(pos, PER_CLASS, replace=False)):
            i, p = idx[k], probs[k]
            ext = os.path.splitext(meta.rel_path[i])[1]
            rows.append({
                "file": f"{lab.lower()}_{n + 1}{ext}", "true": lab, "raw": meta.rel_path[i],
                "model_says": L[int(p.argmax())], "score": round(float(p.max()), 3),
                "right": L[int(p.argmax())] == lab, "sure": bool(p.max() >= thr),
                "scores": {L[j]: round(float(p[j]), 3) for j in range(len(L))},
            })

    shutil.rmtree(OUT, ignore_errors=True)
    os.makedirs(OUT)
    for r in rows:
        shutil.copy(os.path.join(DATA, r["raw"]), os.path.join(OUT, r["file"]))
    right = sum(r["right"] for r in rows)
    lines = [
        "# Sample pictures for testing SkinSight",
        "",
        f"{len(rows)} pictures from the **test** part of fold 0: the app's model never saw them, "
        "or any copy of them, while learning. They were picked at random (5 per class), not "
        "because the model gets them right. Some show skin disease up close.",
        "",
        "## How to test",
        "",
        "1. Copy this folder to your phone (USB, Google Drive or WhatsApp to yourself).",
        "2. Open SkinSight → **Choose from gallery** → pick a picture.",
        "3. Compare with the table below. You can also point the camera at the picture on a laptop screen.",
        "",
        f"On the laptop the model gets **{right} of {len(rows)}** right. The app answers when the top "
        f"score is at least {thr * 100:.0f}%, otherwise it says **Not sure**.",
        "",
        "| File | Really is | Model says | Score | App shows |",
        "|------|-----------|-----------|------:|-----------|",
    ]
    for r in rows:
        mark = "✅" if r["right"] else "❌"
        lines.append(f"| `{r['file']}` | {r['true']} | {mark} {r['model_says']} | "
                     f"{min(99, round(r['score'] * 100))}% | {'answer' if r['sure'] else 'Not sure'} |")
    lines += ["", "Pictures: *Infectious Skin Disease Dataset* (web images; see docs/LICENCES.md)."]
    open(os.path.join(OUT, "README.md"), "w").write("\n".join(lines) + "\n")
    json.dump(rows, open(os.path.join(OUT, "samples.json"), "w"), indent=1)

    shutil.rmtree(APP, ignore_errors=True)
    os.makedirs(APP)
    manifest = []
    for lab in L:
        for r in [r for r in rows if r["true"] == lab][:PER_CLASS_APP]:
            im = Image.open(os.path.join(DATA, r["raw"])).convert("RGB")
            name = os.path.splitext(r["file"])[0] + (".png" if r["raw"].endswith(".png") else ".jpg")
            if name.endswith(".png"):
                im.save(os.path.join(APP, name), optimize=True)
            else:
                im.save(os.path.join(APP, name), quality=92)
            manifest.append({"file": name, "label": lab, "laptop_scores": r["scores"]})
    json.dump(manifest, open(os.path.join(APP, "samples.json"), "w"), indent=1)
    print(f"{len(rows)} samples ({right} right), {len(manifest)} bundled in the app")


if __name__ == "__main__":
    main()
