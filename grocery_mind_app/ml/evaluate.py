"""Step 3: measure how good a trained model is (the "evals").

  ./py.sh evaluate.py --name main       # the app's model, random split
  ./py.sh evaluate.py --name official   # the "new shop visit" model

Writes ml/artifacts/eval/<name>/:
  metrics.json      headline numbers (accuracy, top-3, macro-F1, threshold...)
  per_class.csv     precision / recall / F1 for every class
  confusions.csv    the most common mix-ups (true -> predicted)
  *.png             charts used in the Eval report

Calibration: the raw scores are too modest (label smoothing and class weights
make the model under-confident). A single "temperature" T is fitted on the
VALIDATION photos so that "90% sure" really means right ~90% of the time:
    p_calibrated = p ** (1/T), re-normalised      (same ranking, same accuracy)
export_tflite.py bakes T into the phone model.

The "Not sure" threshold is then chosen on the calibrated VALIDATION scores
(never on test): the lowest confidence at which answered photos are right
>= TARGET of the time.
"""
from __future__ import annotations

import argparse
import json
import os

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "3")

import keras  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
from sklearn.metrics import confusion_matrix, f1_score, precision_recall_fscore_support  # noqa: E402

import chart_style as cs  # noqa: E402
from chart_style import plt  # noqa: E402
from train import ART, WORK, split_indices  # noqa: E402

TARGET = 0.98  # answered photos should be right at least 98% of the time (on val)


def predict(model, x: np.ndarray, idx: np.ndarray, batch: int = 64) -> np.ndarray:
    out = []
    for s in range(0, len(idx), batch):
        out.append(model.predict_on_batch(x[idx[s : s + batch]].astype(np.float32)))
    return np.concatenate(out)


def topk(p: np.ndarray, y: np.ndarray, k: int) -> float:
    return float(np.mean([y[i] in np.argsort(-p[i])[:k] for i in range(len(y))]))


def choose_threshold(p: np.ndarray, y: np.ndarray) -> tuple[float, pd.DataFrame]:
    conf, pred = p.max(1), p.argmax(1)
    rows = []
    for t in np.round(np.arange(0.0, 0.96, 0.01), 2):
        m = conf >= t
        rows.append({"threshold": t, "coverage": m.mean(),
                     "accuracy_answered": (pred[m] == y[m]).mean() if m.any() else 1.0})
    curve = pd.DataFrame(rows)
    ok = curve[curve.accuracy_answered >= TARGET]
    t = float(ok.threshold.iloc[0]) if len(ok) else 0.5
    return t, curve


def apply_temperature(p: np.ndarray, t: float) -> np.ndarray:
    q = np.power(np.clip(p, 1e-12, 1.0), 1.0 / t)
    return q / q.sum(1, keepdims=True)


def fit_temperature(p: np.ndarray, y: np.ndarray) -> float:
    """T that minimises the negative log-likelihood on (validation) photos."""
    best_t, best = 1.0, np.inf
    for t in np.round(np.arange(0.20, 2.01, 0.01), 2):
        nll = -np.log(apply_temperature(p, t)[np.arange(len(y)), y] + 1e-12).mean()
        if nll < best:
            best_t, best = float(t), nll
    return best_t


def ece(p: np.ndarray, y: np.ndarray, bins: int = 10) -> tuple[float, pd.DataFrame]:
    conf, pred = p.max(1), p.argmax(1)
    edges = np.linspace(0, 1, bins + 1)
    rows, e = [], 0.0
    for lo, hi in zip(edges[:-1], edges[1:]):
        m = (conf > lo) & (conf <= hi)
        if m.any():
            acc, c = (pred[m] == y[m]).mean(), conf[m].mean()
            e += m.mean() * abs(acc - c)
            rows.append({"bin": f"{lo:.1f}-{hi:.1f}", "mid": (lo + hi) / 2, "confidence": c,
                         "accuracy": acc, "count": int(m.sum())})
    return float(e), pd.DataFrame(rows)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", default="main")
    args = ap.parse_args()
    cs.apply()

    run_dir = os.path.join(WORK, "runs", args.name)
    info = json.load(open(os.path.join(run_dir, "train_info.json")))
    out = os.path.join(ART, "eval", args.name)
    os.makedirs(out, exist_ok=True)

    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    labels = [l for l in open(os.path.join(ART, "labels.txt")).read().splitlines() if l]
    cat_of = meta.drop_duplicates("label").set_index("label").category.to_dict()
    x = np.load(os.path.join(WORK, "images_224.npy"), mmap_mode="r")
    y = meta.label_id.to_numpy()
    sp = split_indices(meta, info["split"])
    model = keras.models.load_model(os.path.join(run_dir, "best.keras"))

    pv_raw, pt_raw = predict(model, x, sp["val"]), predict(model, x, sp["test"])
    yv, yt = y[sp["val"]], y[sp["test"]]
    temp = fit_temperature(pv_raw, yv)
    ece_raw, _ = ece(pt_raw, yt)
    pv, pt = apply_temperature(pv_raw, temp), apply_temperature(pt_raw, temp)
    np.save(os.path.join(run_dir, "test_probs_raw.npy"), pt_raw)
    np.save(os.path.join(run_dir, "test_probs.npy"), pt)  # calibrated, = what the phone gives
    pred = pt.argmax(1)
    conf = pt.max(1)

    thr, curve = choose_threshold(pv, yv)
    curve.to_csv(os.path.join(out, "threshold_curve_val.csv"), index=False)
    answered = conf >= thr
    e, rel = ece(pt, yt)
    test_meta = meta.iloc[sp["test"]].reset_index(drop=True)
    by_source = {s: float((pred[g.index] == yt[g.index]).mean())
                 for s, g in test_meta.groupby("source")}
    by_cat = {c: float((pred[g.index] == yt[g.index]).mean())
              for c, g in test_meta.groupby("category")}

    metrics = {
        "model": args.name,
        "split": info["split"],
        "test_images": int(len(yt)),
        "accuracy": round(float((pred == yt).mean()), 4),
        "top3": round(topk(pt, yt, 3), 4),
        "top5": round(topk(pt, yt, 5), 4),
        "macro_f1": round(float(f1_score(yt, pred, average="macro")), 4),
        "balanced_accuracy": round(float(np.mean([(pred[yt == c] == c).mean()
                                                  for c in np.unique(yt)])), 4),
        "accuracy_by_source": {k: round(v, 4) for k, v in by_source.items()},
        "test_images_by_source": {k: int(v) for k, v in test_meta.groupby("source").size().items()},
        "accuracy_by_category": {k: round(v, 4) for k, v in by_cat.items()},
        "threshold": thr,
        "threshold_target_val_accuracy": TARGET,
        "test_coverage_at_threshold": round(float(answered.mean()), 4),
        "test_accuracy_when_answered": round(float((pred[answered] == yt[answered]).mean()), 4),
        "test_mistakes_caught_by_threshold": round(
            float((~answered[pred != yt]).mean()) if (pred != yt).any() else 1.0, 4),
        "temperature": temp,
        "expected_calibration_error_before": round(ece_raw, 4),
        "expected_calibration_error": round(e, 4),
        "train": info,
    }
    json.dump(metrics, open(os.path.join(out, "metrics.json"), "w"), indent=2)

    # Per-class table.
    pr, rc, f1, sup = precision_recall_fscore_support(yt, pred, labels=range(len(labels)), zero_division=0)
    per = pd.DataFrame({"label": labels, "category": [cat_of[l] for l in labels],
                        "precision": pr.round(3), "recall": rc.round(3), "f1": f1.round(3),
                        "test_photos": sup})
    per.to_csv(os.path.join(out, "per_class.csv"), index=False)

    # Mix-ups.
    cm = confusion_matrix(yt, pred, labels=range(len(labels)))
    pairs = [(labels[i], labels[j], int(cm[i, j])) for i in range(len(labels))
             for j in range(len(labels)) if i != j and cm[i, j] > 0]
    pairs.sort(key=lambda r: -r[2])
    pd.DataFrame(pairs, columns=["true", "predicted", "count"]).to_csv(
        os.path.join(out, "confusions.csv"), index=False)

    charts(out, metrics, per, pairs, curve, thr, rel, pt, yt, test_meta, labels, x, sp, cat_of)
    print(json.dumps({k: v for k, v in metrics.items() if k != "train"}, indent=1))


def charts(out, metrics, per, pairs, curve, thr, rel, pt, yt, test_meta, labels, x, sp, cat_of):
    order = list(cs.CATEGORY_COLORS)

    # 1) Recall per class (dot plot), sorted within category.
    p = per.assign(o=per.category.map(order.index)).sort_values(["o", "recall"], ascending=[True, False])
    fig, ax = plt.subplots(figsize=(7.5, 11))
    yy = np.arange(len(p))[::-1]
    ax.hlines(yy, 0, p.recall * 100, color=cs.GRID, linewidth=2)
    ax.scatter(p.recall * 100, yy, s=46, c=[cs.CATEGORY_COLORS[c] for c in p.category],
               edgecolors="white", linewidths=1.5, zorder=3)
    for yi, (_, r) in zip(yy, p.iterrows()):
        ax.text(101.5, yi, f"{r.recall * 100:.0f}%  ({r.test_photos})", va="center", fontsize=6.5, color=cs.MUTED)
    ax.set_yticks(yy, p.label, fontsize=7.5)
    ax.set_xlim(0, 112)
    ax.set_xticks(range(0, 101, 20))
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("recall: % of this class's test photos named correctly  (test photos)")
    ax.set_title("How often each item is recognised")
    handles = [plt.Line2D([], [], marker="o", ls="", color=c, markersize=7) for c in cs.CATEGORY_COLORS.values()]
    ax.legend(handles, order, loc="lower left", fontsize=8)
    fig.savefig(os.path.join(out, "per_class_recall.png"))
    plt.close(fig)

    # 2) Most common mix-ups.
    top = pairs[:12][::-1]
    if top:
        fig, ax = plt.subplots(figsize=(7.5, 4))
        ax.barh(range(len(top)), [c for _, _, c in top], color=cs.ACCENT, height=0.65)
        ax.set_yticks(range(len(top)), [f"{a}  →  {b}" for a, b, _ in top], fontsize=8)
        for i, (_, _, c) in enumerate(top):
            ax.text(c + 0.1, i, str(c), va="center", fontsize=7.5, color=cs.MUTED)
        ax.grid(axis="y", visible=False)
        ax.xaxis.set_major_locator(plt.MaxNLocator(integer=True))
        ax.set_xlabel("test photos  (true item → what the model said)")
        ax.set_title("Most common mix-ups")
        fig.savefig(os.path.join(out, "confusions.png"))
        plt.close(fig)

    # 3) Category-level confusion (4x4).
    yc = np.array([order.index(cat_of[labels[i]]) for i in yt])
    pc = np.array([order.index(cat_of[labels[i]]) for i in pt.argmax(1)])
    m = confusion_matrix(yc, pc, labels=range(4))
    mn = m / m.sum(1, keepdims=True)
    fig, ax = plt.subplots(figsize=(5.2, 4.2))
    ax.imshow(mn, cmap="Blues", vmin=0, vmax=1)
    for i in range(4):
        for j in range(4):
            ax.text(j, i, f"{mn[i, j] * 100:.1f}%\n({m[i, j]})", ha="center", va="center", fontsize=8,
                    color="white" if mn[i, j] > 0.6 else cs.TEXT)
    ax.set_xticks(range(4), order, rotation=20)
    ax.set_yticks(range(4), order)
    ax.set_xlabel("model said")
    ax.set_ylabel("true category")
    ax.grid(False)
    ax.set_title("Category mix-ups (rows add up to 100%)")
    fig.savefig(os.path.join(out, "category_confusion.png"))
    plt.close(fig)

    # 4) Threshold trade-off (val): both lines are percentages, one axis.
    fig, ax = plt.subplots(figsize=(7.5, 3.4))
    ax.plot(curve.threshold * 100, curve.coverage * 100, color=cs.ACCENT, lw=2, label="photos answered")
    ax.plot(curve.threshold * 100, curve.accuracy_answered * 100, color="#f47230", lw=2,
            label="answers that are right")
    ax.axvline(thr * 100, color=cs.MUTED, lw=1, ls="--")
    ax.text(thr * 100 + 1, 52, f'"Not sure" below {thr * 100:.0f}%', fontsize=8, color=cs.TEXT)
    ax.set_xlabel("confidence threshold (%) — validation photos")
    ax.set_ylabel("%")
    ax.set_ylim(50, 101)
    ax.legend(loc="lower left")
    ax.set_title("Answer less, be right more: choosing the threshold")
    fig.savefig(os.path.join(out, "threshold.png"))
    plt.close(fig)

    # 5) Calibration: is "80% sure" right 80% of the time?
    fig, ax = plt.subplots(figsize=(5.2, 4.4))
    ax.plot([0, 100], [0, 100], color=cs.MUTED, lw=1, ls="--", label="perfect")
    ax.plot(rel.confidence * 100, rel.accuracy * 100, color=cs.GRID, lw=1.5, zorder=1)
    ax.scatter(rel.confidence * 100, rel.accuracy * 100, s=20 + 300 * rel["count"] / rel["count"].max(),
               color=cs.ACCENT, edgecolors="white", linewidths=1.5, zorder=3, label="model (dot size = photos)")
    for _, r in rel.iterrows():
        if r["count"] < 30:
            ax.annotate(f"n={int(r['count'])}", (r.confidence * 100, r.accuracy * 100), fontsize=6.5,
                        color=cs.MUTED, xytext=(5, -10), textcoords="offset points")
    ax.set_xlabel("model's confidence (%)")
    ax.set_ylabel("actually right (%)")
    ax.set_xlim(0, 100)
    ax.set_ylim(0, 100)
    ax.legend(loc="upper left")
    ax.set_title(f"Calibration (ECE {metrics['expected_calibration_error'] * 100:.1f}%, "
                 f"was {metrics['expected_calibration_error_before'] * 100:.1f}%)")
    fig.savefig(os.path.join(out, "calibration.png"))
    plt.close(fig)

    # 6) Example mistakes.
    wrong = np.where(pt.argmax(1) != yt)[0]
    rng = np.random.default_rng(0)
    pick = rng.choice(wrong, size=min(12, len(wrong)), replace=False) if len(wrong) else []
    if len(pick):
        fig, axes = plt.subplots(3, 4, figsize=(7.5, 6.6))
        for ax in axes.ravel():
            ax.axis("off")
        for ax, i in zip(axes.ravel(), pick):
            ax.imshow(x[sp["test"][i]])
            ax.set_title(f"is: {labels[yt[i]]}\nsaid: {labels[pt[i].argmax()]} ({pt[i].max() * 100:.0f}%)",
                         fontsize=7, loc="center", fontweight="normal")
        fig.suptitle("Some test photos the model got wrong", x=0.01, ha="left", fontweight="bold")
        fig.savefig(os.path.join(out, "mistakes.png"))
        plt.close(fig)


if __name__ == "__main__":
    main()
