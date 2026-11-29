"""Step 3b: charts and numbers that describe the data and its duplicates.

Writes ml/artifacts/charts/data_*.png and ml/artifacts/data_summary.json.
Run after find_duplicates.py and splits.py:  ./py.sh data_report.py
"""
import json
import os

import numpy as np
import pandas as pd

import chart_style as cs
import splits
from chart_style import plt

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(HERE, "work")
ART = os.path.join(HERE, "artifacts")
CHARTS = os.path.join(ART, "charts")


def no_axes(ax):
    ax.set_xticks([]), ax.set_yticks([])
    ax.grid(False)
    for s in ax.spines.values():
        s.set_visible(False)


def pair_sheet(x, meta, pairs, title, path, n=6, seed=0):
    rng = np.random.default_rng(seed)
    q = pairs.iloc[rng.permutation(len(pairs))[:n]]
    fig, axes = plt.subplots(2, n, figsize=(7.5, 3.2))
    for k, (a, b, s, p) in enumerate(zip(q.a, q.b, q.sim, q.pixel)):
        for row, i in enumerate((a, b)):
            ax = axes[row, k]
            ax.imshow(x[i])
            no_axes(ax)
            ax.set_title(f"{meta.label[i]}\n{meta.rel_path[i].split('/')[0]}", fontsize=6.5,
                         loc="center", fontweight="normal", pad=2)
        axes[1, k].set_xlabel(f"fingerprint {s:.2f}\npixel {p:.2f}", fontsize=6.5, color=cs.MUTED)
    fig.suptitle(title, x=0.01, ha="left", fontweight="bold")
    fig.savefig(path)
    plt.close(fig)


def main() -> None:
    cs.apply()
    os.makedirs(CHARTS, exist_ok=True)
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    pairs = pd.read_csv(os.path.join(WORK, "pairs.csv"))
    labels = [l for l in open(os.path.join(ART, "labels.txt")).read().splitlines() if l]
    x = np.load(os.path.join(WORK, "images_224.npy"), mmap_mode="r")
    ok = splits.usable(meta)

    # 1) Photos vs different pictures per class.
    photos = meta.groupby("label").size().reindex(labels)
    unique = ok.drop_duplicates(["group", "label"]).groupby("label").size().reindex(labels)
    fig, ax = plt.subplots(figsize=(7.5, 2.8))
    yy = np.arange(len(labels))[::-1]
    h = 0.36
    b1 = ax.barh(yy + h / 2 + 0.01, photos, h, color=[cs.CLASS_COLORS[l] for l in labels], alpha=0.35,
                 label="photos in the folders")
    b2 = ax.barh(yy - h / 2 - 0.01, unique, h, color=[cs.CLASS_COLORS[l] for l in labels],
                 label="different pictures (duplicate groups, conflicts removed)")
    ax.bar_label(b1, fontsize=7.5, color=cs.MUTED, padding=3)
    ax.bar_label(b2, fontsize=7.5, color=cs.TEXT, padding=3)
    ax.set_yticks(yy, labels)
    ax.grid(axis="y", visible=False)
    ax.set_xlim(0, photos.max() * 1.12)
    ax.set_title(f"{len(meta):,} photos, but only {int(unique.sum())} duplicate groups", pad=22)
    ax.legend(loc="lower left", bbox_to_anchor=(0, 1.0), ncol=2, fontsize=7.5)
    fig.savefig(os.path.join(CHARTS, "data_class_counts.png"))
    plt.close(fig)

    # 2) How many copies does a picture have?
    sizes = ok.drop_duplicates("group").group_size.clip(upper=8).value_counts().sort_index()
    fig, ax = plt.subplots(figsize=(7.5, 2.4))
    bars = ax.bar(sizes.index.astype(str).str.replace("8", "8+"), sizes, 0.6, color=cs.ACCENT)
    ax.bar_label(bars, fontsize=7.5, color=cs.MUTED, padding=2)
    ax.grid(axis="x", visible=False)
    ax.set_xlabel("photos in the group (group size)")
    ax.set_ylabel("groups")
    ax.set_title("Most groups have 2 photos: one in Dataset_1, one in Dataset_2")
    fig.savefig(os.path.join(CHARTS, "data_group_sizes.png"))
    plt.close(fig)

    # 3) Example copies, borderline links, and label conflicts.
    lk = pairs[pairs.linked & pairs.same_label]
    pair_sheet(x, meta, lk[lk.a.map(meta.source) != lk.b.map(meta.source)],
               "Copies across the two sub-sets (resized, sometimes cropped or flipped)",
               os.path.join(CHARTS, "data_copies.png"))
    pair_sheet(x, meta, lk[(lk.pixel < 0.95) & (lk.sim < 0.95)],
               "Harder copies found by the pixel check (crops of one photo)",
               os.path.join(CHARTS, "data_copies_hard.png"), seed=3)
    pair_sheet(x, meta, pairs[pairs.grouped & ~pairs.linked],
               "Kept together by the loose group rule (stretched copies, same photo shoot)",
               os.path.join(CHARTS, "data_grouped_loose.png"), seed=1)
    pair_sheet(x, meta, pairs[~pairs.grouped & (pairs.sim >= 0.87)],
               "Similar but NOT grouped (different photos)", os.path.join(CHARTS, "data_not_copies.png"), seed=1)
    bad = pairs[pairs.linked & ~pairs.same_label]
    pair_sheet(x, meta, bad, "Label conflicts: the same picture under two labels (dropped)",
               os.path.join(CHARTS, "data_conflicts.png"), seed=2)

    # 4) Four example pictures per class.
    fig, axes = plt.subplots(4, 6, figsize=(7.5, 5.4))
    for r, l in enumerate(labels):
        idx = ok[ok.label == l].drop_duplicates("group").sample(6, random_state=4).index
        for c, i in enumerate(idx):
            axes[r, c].imshow(x[i])
            no_axes(axes[r, c])
        axes[r, 0].set_ylabel(l, color=cs.TEXT, fontsize=9)
    fig.suptitle("Example pictures of each class", x=0.01, ha="left", fontweight="bold")
    fig.savefig(os.path.join(CHARTS, "data_examples.png"))
    plt.close(fig)

    dup = json.load(open(os.path.join(ART, "duplicates.json")))
    summary = {
        "photos": int(len(meta)),
        "photos_per_class": photos.to_dict(),
        "photos_per_subset": meta.groupby("source").size().to_dict(),
        "groups_per_class": unique.to_dict(),
        "groups": int(unique.sum()),
        "dropped_conflict_photos": int(meta.conflict.sum()),
        "dropped_mixed_group_photos": int((~meta.conflict).sum() - len(ok)),
        "usable_photos": int(len(ok)),
        "group_size_counts": ok.drop_duplicates("group").group_size.value_counts().sort_index().to_dict(),
        "imbalance_ratio": round(float(unique.max() / unique.min()), 1),
        "duplicates": dup,
    }
    with open(os.path.join(ART, "data_summary.json"), "w") as f:
        json.dump(summary, f, indent=2, default=int)
    print(json.dumps(summary, indent=1, default=int))


if __name__ == "__main__":
    main()
