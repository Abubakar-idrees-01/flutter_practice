"""Step 5b: robustness - does the model survive "bad" phone photos?

  ./py.sh robustness.py        (after evaluate.py --summary)

Every test picture of every fold is damaged in one way at a time (darker,
brighter, blurry, tilted, heavy JPEG, rash further away, sensor noise, less
colour, warm indoor light, cool light) and checked again by the fold's model
that never saw it. Phone photos have exactly these problems.
For each damage: accuracy, and how often the app would say "Not sure"
(calibrated score below the threshold) - ideally it gets less sure, not wrong.
Writes ml/artifacts/eval/robustness.json, robustness.png, robustness_examples.png
"""
from __future__ import annotations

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
from evaluate import FOLDS, OUT, WORK, apply_temperature  # noqa: E402

RNG = np.random.default_rng(0)


def jpeg(im, q):
    b = io.BytesIO()
    im.save(b, "JPEG", quality=q)
    return Image.open(io.BytesIO(b.getvalue())).convert("RGB")


def further(im, scale):
    """Rash takes less of the frame: shrink and pad with blurred edges."""
    s = int(224 * scale)
    bg = im.filter(ImageFilter.GaussianBlur(12))
    bg.paste(im.resize((s, s), Image.Resampling.BILINEAR), ((224 - s) // 2, (224 - s) // 2))
    return bg


def noise(im, sd):
    a = np.asarray(im).astype(np.float32) + RNG.normal(0, sd, (224, 224, 3))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def cast(im, r, g, b):
    a = np.asarray(im).astype(np.float32) * np.array([r, g, b])
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


DAMAGE = {
    "original": lambda im: im,
    "darker (-40%)": lambda im: ImageEnhance.Brightness(im).enhance(0.6),
    "brighter (+40%)": lambda im: ImageEnhance.Brightness(im).enhance(1.4),
    "blurry": lambda im: im.filter(ImageFilter.GaussianBlur(2.0)),
    "tilted 20°": lambda im: im.rotate(20, resample=Image.Resampling.BILINEAR, fillcolor=(120, 120, 120)),
    "heavy JPEG (q=20)": lambda im: jpeg(im, 20),
    "rash further away (60%)": lambda im: further(im, 0.6),
    "sensor noise": lambda im: noise(im, 12),
    "less colour (-60%)": lambda im: ImageEnhance.Color(im).enhance(0.4),
    "warm indoor light": lambda im: cast(im, 1.08, 0.97, 0.80),
    "cool light": lambda im: cast(im, 0.88, 0.98, 1.10),
}


def main() -> None:
    cs.apply()
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    metrics = json.load(open(os.path.join(OUT, "metrics.json")))
    temp, thr = metrics["temperature"], metrics["threshold"]
    x = np.load(os.path.join(WORK, "images_224.npy"), mmap_mode="r")
    y_all = meta.label_id.to_numpy()

    preds = {n: [] for n in DAMAGE}
    confs = {n: [] for n in DAMAGE}
    ys = []
    for f in metrics["folds"]:
        run = os.path.join(WORK, "runs", f)
        idx = np.load(os.path.join(run, "test_idx.npy"))
        model = keras.models.load_model(os.path.join(run, "best.keras"))
        ys.append(y_all[idx])
        for name, fn in DAMAGE.items():
            batch = np.stack([np.asarray(fn(Image.fromarray(np.asarray(x[i]))), dtype=np.float32) for i in idx])
            p = np.concatenate([model.predict_on_batch(batch[s:s + 64]) for s in range(0, len(batch), 64)])
            p = apply_temperature(p, temp)
            preds[name].append(p.argmax(1))
            confs[name].append(p.max(1))
        print(f, "done")
    y = np.concatenate(ys)
    res = {}
    for name in DAMAGE:
        pr, cf = np.concatenate(preds[name]), np.concatenate(confs[name])
        ans = cf >= thr
        res[name] = {"accuracy": round(float((pr == y).mean()), 4),
                     "not_sure_rate": round(float((~ans).mean()), 4),
                     "accuracy_when_answered": round(float((pr[ans] == y[ans]).mean()), 4),
                     "mean_confidence": round(float(cf.mean()), 4)}
        print(name, res[name])
    res["_test_pictures"] = int(len(y))
    json.dump(res, open(os.path.join(OUT, "robustness.json"), "w"), indent=2)

    names = [n for n in DAMAGE][::-1]
    acc = [res[n]["accuracy"] * 100 for n in names]
    unsure = [res[n]["not_sure_rate"] * 100 for n in names]
    base = res["original"]["accuracy"] * 100
    fig, ax = plt.subplots(figsize=(7.5, 4.2))
    colors = [cs.GOOD if n == "original" else cs.ACCENT for n in names]
    ax.barh(range(len(names)), acc, color=colors, height=0.62)
    for i, (a, u) in enumerate(zip(acc, unsure)):
        d = a - base
        ax.text(a + 0.8, i, f"{a:.1f}%" + (f" ({d:+.1f})" if names[i] != "original" else "")
                + f"   · Not sure {u:.0f}%", va="center", fontsize=7.5, color=cs.MUTED)
    ax.set_yticks(range(len(names)), names, fontsize=8)
    ax.set_xlim(0, 125)
    ax.set_xticks(range(0, 101, 20))
    ax.grid(axis="y", visible=False)
    ax.set_xlabel(f"accuracy on all {len(y)} test pictures (%)  ·  share the app would call Not sure")
    ax.set_title("Robustness: accuracy when photos are damaged")
    fig.savefig(os.path.join(OUT, "robustness.png"))
    plt.close(fig)

    idx0 = np.load(os.path.join(WORK, "runs", metrics["folds"][0], "test_idx.npy"))
    im = Image.fromarray(np.asarray(x[idx0[5]]))
    fig, axes = plt.subplots(1, len(DAMAGE), figsize=(7.5, 1.25))
    for ax, (n, fn) in zip(axes, DAMAGE.items()):
        ax.imshow(fn(im))
        ax.set_title(n.split(" (")[0].replace(" light", "\nlight").replace("further away", "further\naway"),
                     fontsize=5.5, loc="center", fontweight="normal")
        ax.axis("off")
    fig.savefig(os.path.join(OUT, "robustness_examples.png"))
    plt.close(fig)


if __name__ == "__main__":
    main()
