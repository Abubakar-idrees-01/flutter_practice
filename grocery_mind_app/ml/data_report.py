"""Step 1b: charts and numbers that describe the cleaned dataset.

Writes ml/artifacts/charts/data_*.png and ml/artifacts/data_summary.json.
Run after prepare_data.py:  ../.venv/bin/python data_report.py
"""
import json
import os

import numpy as np
import pandas as pd
from PIL import Image

import chart_style as cs
from chart_style import plt

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(HERE, "work")
ART = os.path.join(HERE, "artifacts")
CHARTS = os.path.join(ART, "charts")
RAW = os.path.join(HERE, "..", "GroceryMerged")


def main() -> None:
    cs.apply()
    os.makedirs(CHARTS, exist_ok=True)
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    labels = [l for l in open(os.path.join(ART, "labels.txt")).read().splitlines() if l]
    cat = meta.drop_duplicates("label").set_index("label").category

    # 1) Photos per class, coloured by category, sorted within category.
    counts = meta.groupby("label").size()
    order = sorted(labels, key=lambda l: (list(cs.CATEGORY_COLORS).index(cat[l]), -counts[l]))
    fig, ax = plt.subplots(figsize=(7.5, 11))
    y = np.arange(len(order))[::-1]
    ax.barh(y, [counts[l] for l in order], color=[cs.CATEGORY_COLORS[cat[l]] for l in order],
            height=0.72, edgecolor="white", linewidth=1)
    for yi, l in zip(y, order):
        ax.text(counts[l] + 6, yi, str(counts[l]), va="center", fontsize=7, color=cs.MUTED)
    ax.set_yticks(y, order, fontsize=7.5)
    ax.set_ylim(-0.8, len(order) - 0.2)
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("photos (train + val + test, originals only)")
    ax.set_title("Photos per class — 65 classes, 9,890 photos")
    handles = [plt.Rectangle((0, 0), 1, 1, color=c) for c in cs.CATEGORY_COLORS.values()]
    ax.legend(handles, cs.CATEGORY_COLORS.keys(), loc="lower right")
    fig.savefig(os.path.join(CHARTS, "data_class_counts.png"))
    plt.close(fig)

    # 2) Split sizes per category (small table-like grouped bars).
    tab = meta.pivot_table(index="category", columns="split", values="label", aggfunc="size")
    tab = tab.loc[list(cs.CATEGORY_COLORS), ["train", "val", "test"]]
    fig, ax = plt.subplots(figsize=(7.5, 2.6))
    x = np.arange(3)
    w = 0.2
    for i, c in enumerate(tab.index):
        bars = ax.bar(x + (i - 1.5) * w, tab.loc[c], w * 0.92, color=cs.CATEGORY_COLORS[c], label=c)
        ax.bar_label(bars, fontsize=7, color=cs.MUTED, padding=2)
    ax.set_xticks(x, ["train (70%)", "val (20%)", "test (10%)"])
    ax.grid(axis="x", visible=False)
    ax.set_title("How the photos are split")
    ax.legend(ncol=4, loc="upper right", fontsize=8)
    fig.savefig(os.path.join(CHARTS, "data_splits.png"))
    plt.close(fig)

    # 3) Before / after cleaning for a few Freiburg photos (grey bars removed).
    imgs = np.load(os.path.join(WORK, "images_224.npy"), mmap_mode="r")
    fr = meta[(meta.source == "freiburg") & (meta.split == "val")]
    picks = []
    for i, r in fr.iterrows():
        if r.label in {meta.label[j] for j, _ in picks}:
            continue
        a = np.asarray(Image.open(os.path.join(RAW, r.rel_path)).convert("RGB"))
        if (a[:, 0] == 128).all() or (a[0] == 128).all():
            picks.append((i, a))
        if len(picks) == 4:
            break
    fig, axes = plt.subplots(2, 4, figsize=(7.5, 4))
    for k, (i, a) in enumerate(picks):
        axes[0, k].imshow(a)
        axes[1, k].imshow(imgs[i])
        axes[0, k].set_title(meta.label[i], fontsize=8, loc="center", fontweight="normal")
    for a in axes.ravel():
        a.set_xticks([]), a.set_yticks([])
        a.grid(False)
    axes[0, 0].set_ylabel("raw (grey bars)", color=cs.TEXT)
    axes[1, 0].set_ylabel("cleaned (224 px)", color=cs.TEXT)
    fig.suptitle("Cleaning: grey bars cut off, centre square kept", x=0.01, ha="left", fontweight="bold")
    fig.savefig(os.path.join(CHARTS, "data_cleaning.png"))
    plt.close(fig)

    # 4) One example photo per class (contact sheet).
    fig, axes = plt.subplots(9, 8, figsize=(7.5, 9.2))
    first = meta[meta.split == "train"].groupby("label").head(1)
    first_idx = dict(zip(first.label, first.index))
    for ax, l in zip(axes.ravel(), labels):
        ax.imshow(imgs[first_idx[l]])
        ax.set_title(l, fontsize=6.5, loc="center", fontweight="normal", pad=2)
    for ax in axes.ravel():
        ax.set_xticks([]), ax.set_yticks([])
        ax.grid(False)
        for s in ax.spines.values():
            s.set_visible(False)
    fig.suptitle("One training photo of every class", x=0.01, ha="left", fontweight="bold")
    fig.savefig(os.path.join(CHARTS, "data_examples.png"))
    plt.close(fig)

    summary = {
        "classes": len(labels),
        "photos": int(len(meta)),
        "per_split": meta.groupby("split").size().to_dict(),
        "per_category_classes": meta.drop_duplicates("label").groupby("category").size().to_dict(),
        "per_category_photos": meta.groupby("category").size().to_dict(),
        "smallest_classes": counts.sort_values().head(5).to_dict(),
        "largest_classes": counts.sort_values().tail(5).to_dict(),
        "imbalance_ratio": round(float(counts.max() / counts.min()), 1),
    }
    with open(os.path.join(ART, "data_summary.json"), "w") as f:
        json.dump(summary, f, indent=2)
    print(json.dumps(summary, indent=1))


if __name__ == "__main__":
    main()
