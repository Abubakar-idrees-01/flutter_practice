"""Step 3b: robustness eval - does the model survive "bad" phone photos?

  ./py.sh robustness.py --name main

Takes every test photo, damages it in one way at a time (darker, brighter,
blurry, tilted, heavy JPEG, item smaller in frame, sensor noise) and measures
accuracy again. Real kitchen photos have exactly these problems.
Writes ml/artifacts/eval/<name>/robustness.json and robustness.png.
"""
from __future__ import annotations

import argparse
import io
import json
import os

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "3")

import keras  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
from PIL import Image, ImageEnhance, ImageFilter  # noqa: E402

import chart_style as cs  # noqa: E402
from chart_style import plt  # noqa: E402
from train import ART, WORK, split_indices  # noqa: E402

RNG = np.random.default_rng(0)


def jpeg(im: Image.Image, q: int) -> Image.Image:
    b = io.BytesIO()
    im.save(b, "JPEG", quality=q)
    return Image.open(io.BytesIO(b.getvalue())).convert("RGB")


def smaller(im: Image.Image, scale: float) -> Image.Image:
    """Item takes less of the frame: shrink and pad with blurred edges."""
    s = int(224 * scale)
    bg = im.resize((224, 224)).filter(ImageFilter.GaussianBlur(12))
    bg.paste(im.resize((s, s), Image.Resampling.BILINEAR), ((224 - s) // 2, (224 - s) // 2))
    return bg


def noise(im: Image.Image, sd: float) -> Image.Image:
    a = np.asarray(im).astype(np.float32) + RNG.normal(0, sd, (224, 224, 3))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


DAMAGE = {
    "original": lambda im: im,
    "darker (-40%)": lambda im: ImageEnhance.Brightness(im).enhance(0.6),
    "brighter (+40%)": lambda im: ImageEnhance.Brightness(im).enhance(1.4),
    "blurry": lambda im: im.filter(ImageFilter.GaussianBlur(2.0)),
    "tilted 20°": lambda im: im.rotate(20, resample=Image.Resampling.BILINEAR, fillcolor=(120, 120, 120)),
    "heavy JPEG (q=20)": lambda im: jpeg(im, 20),
    "item smaller (60%)": lambda im: smaller(im, 0.6),
    "sensor noise": lambda im: noise(im, 12),
    "less colour (-60%)": lambda im: ImageEnhance.Color(im).enhance(0.4),
}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", default="main")
    args = ap.parse_args()
    cs.apply()

    run_dir = os.path.join(WORK, "runs", args.name)
    info = json.load(open(os.path.join(run_dir, "train_info.json")))
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    x = np.load(os.path.join(WORK, "images_224.npy"), mmap_mode="r")
    idx = split_indices(meta, info["split"])["test"]
    y = meta.label_id.to_numpy()[idx]
    model = keras.models.load_model(os.path.join(run_dir, "best.keras"))

    res = {}
    for name, fn in DAMAGE.items():
        batch = np.stack([np.asarray(fn(Image.fromarray(np.asarray(x[i]))), dtype=np.float32) for i in idx])
        p = np.concatenate([model.predict_on_batch(batch[s : s + 64]) for s in range(0, len(batch), 64)])
        res[name] = {"accuracy": round(float((p.argmax(1) == y).mean()), 4),
                     "top3": round(float(np.mean([y[i] in np.argsort(-p[i])[:3] for i in range(len(y))])), 4),
                     "mean_confidence": round(float(p.max(1).mean()), 4)}
        print(name, res[name])

    out = os.path.join(ART, "eval", args.name)
    json.dump(res, open(os.path.join(out, "robustness.json"), "w"), indent=2)

    names = list(res)[::-1]
    acc = [res[n]["accuracy"] * 100 for n in names]
    base = res["original"]["accuracy"] * 100
    fig, ax = plt.subplots(figsize=(7.5, 3.8))
    colors = [cs.ACCENT if n != "original" else cs.GOOD for n in names]
    ax.barh(range(len(names)), acc, color=colors, height=0.62)
    for i, a in enumerate(acc):
        d = a - base
        ax.text(a + 0.6, i, f"{a:.1f}%" + (f"  ({d:+.1f})" if names[i] != "original" else ""),
                va="center", fontsize=7.5, color=cs.MUTED)
    ax.set_yticks(range(len(names)), names, fontsize=8)
    ax.set_xlim(0, 108)
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("top-1 accuracy on the test photos (%)")
    ax.set_title("Robustness: accuracy when photos are damaged")
    fig.savefig(os.path.join(out, "robustness.png"))
    plt.close(fig)

    # Example of each damage on one photo.
    im = Image.fromarray(np.asarray(x[idx[3]]))
    fig, axes = plt.subplots(1, len(DAMAGE), figsize=(7.5, 1.35))
    for ax, (n, fn) in zip(axes, DAMAGE.items()):
        ax.imshow(fn(im))
        ax.set_title(n.split(" (")[0], fontsize=6, loc="center", fontweight="normal")
        ax.axis("off")
    fig.savefig(os.path.join(out, "robustness_examples.png"))
    plt.close(fig)


if __name__ == "__main__":
    main()
