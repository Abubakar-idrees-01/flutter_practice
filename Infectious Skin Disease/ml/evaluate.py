"""Step 5: measure how good the models are (the "evals").

  ./py.sh evaluate.py --split fold0     # predictions of one run -> work/runs/fold0/
  ./py.sh evaluate.py --summary         # all runs together -> artifacts/eval/

Why 5 folds: one test set here is only ~135 pictures, so one number would be
shaky (a single photo moves accuracy by 0.7%). With 5 folds every picture is
tested exactly once by a model that never saw it (or any copy of it), giving
~680 test pictures. We report the mean and spread over folds, and 95% ranges
from bootstrapping (re-sampling the test pictures 2,000 times).

Calibration: one "temperature" T is fitted on the VALIDATION pictures of all
folds so that "90% sure" really means right ~90% of the time:
    p_calibrated = p ** (1/T), re-normalised      (same ranking, same accuracy)
The "Not sure" threshold is then chosen on the calibrated VALIDATION scores,
never on test: the lowest score at which answered pictures are right >= 95% of
the time, but never below 50%. export_tflite.py bakes T into the phone model.

Writes ml/artifacts/eval/:
  metrics.json     headline numbers
  per_class.csv    precision / recall / F1 (+ 95% ranges) per class
  per_fold.csv     accuracy etc. for every fold
  *.png            charts for the Eval report
"""
from __future__ import annotations

import argparse
import json
import os

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "3")

import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
from sklearn.metrics import (confusion_matrix, f1_score,  # noqa: E402
                             precision_recall_fscore_support, roc_auc_score)

import chart_style as cs  # noqa: E402
import splits  # noqa: E402
from chart_style import plt  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(HERE, "work")
ART = os.path.join(HERE, "artifacts")
OUT = os.path.join(ART, "eval")
FOLDS = [f"fold{k}" for k in range(splits.N_FOLDS)]
TARGET = 0.95   # answered pictures should be right >= 95% of the time (on val)
MIN_THRESHOLD = 0.5  # never "answer" with less than half the score, whatever val says
SEED = 42


def labels() -> list[str]:
    return [l for l in open(os.path.join(ART, "labels.txt")).read().splitlines() if l]


def predict(model, x, idx, batch=64) -> np.ndarray:
    return np.concatenate([model.predict_on_batch(x[idx[s:s + batch]].astype(np.float32))
                           for s in range(0, len(idx), batch)])


def run_predictions(split: str) -> None:
    import keras
    run = os.path.join(WORK, "runs", split)
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    x = np.load(os.path.join(WORK, "images_224.npy"), mmap_mode="r")
    sp = splits.get(meta, split)
    model = keras.models.load_model(os.path.join(run, "best.keras"))
    for part in ("val", "test"):
        np.save(os.path.join(run, f"{part}_idx.npy"), sp[part])
        np.save(os.path.join(run, f"{part}_probs.npy"), predict(model, x, sp[part]))
    p, y = np.load(os.path.join(run, "test_probs.npy")), meta.label_id.to_numpy()[sp["test"]]
    print(f"{split}: test accuracy {(p.argmax(1) == y).mean():.3f} on {len(y)} pictures")


# ---------- calibration helpers ----------
def apply_temperature(p, t):
    q = np.power(np.clip(p, 1e-12, 1.0), 1.0 / t)
    return q / q.sum(1, keepdims=True)


def fit_temperature(p, y):
    ts = np.round(np.arange(0.2, 2.01, 0.01), 2)
    nll = [-np.log(apply_temperature(p, t)[np.arange(len(y)), y] + 1e-12).mean() for t in ts]
    return float(ts[int(np.argmin(nll))])


def ece(p, y, bins=10):
    conf, pred = p.max(1), p.argmax(1)
    edges = np.linspace(0, 1, bins + 1)
    rows, e = [], 0.0
    for lo, hi in zip(edges[:-1], edges[1:]):
        m = (conf > lo) & (conf <= hi)
        if m.any():
            acc, c = (pred[m] == y[m]).mean(), conf[m].mean()
            e += m.mean() * abs(acc - c)
            rows.append({"confidence": c, "accuracy": acc, "count": int(m.sum())})
    return float(e), pd.DataFrame(rows)


def threshold_curve(p, y):
    conf, pred = p.max(1), p.argmax(1)
    rows = []
    for t in np.round(np.arange(0.25, 0.99, 0.01), 2):
        m = conf >= t
        rows.append({"threshold": t, "coverage": m.mean(),
                     "accuracy_answered": (pred[m] == y[m]).mean() if m.any() else 1.0})
    return pd.DataFrame(rows)


def bootstrap(y, pred, fn, n=2000):
    rng = np.random.default_rng(SEED)
    vals = [fn(y[i], pred[i]) for i in (rng.integers(0, len(y), len(y)) for _ in range(n))]
    return [round(float(np.nanpercentile(vals, 2.5)), 4), round(float(np.nanpercentile(vals, 97.5)), 4)]


def load_run(split, part, meta):
    run = os.path.join(WORK, "runs", split)
    idx = np.load(os.path.join(run, f"{part}_idx.npy"))
    return idx, np.load(os.path.join(run, f"{part}_probs.npy")), meta.label_id.to_numpy()[idx]


def summary() -> None:
    cs.apply()
    os.makedirs(OUT, exist_ok=True)
    meta = pd.read_csv(os.path.join(WORK, "meta.csv"))
    L = labels()
    n = len(L)
    done = [f for f in FOLDS if os.path.exists(os.path.join(WORK, "runs", f, "test_probs.npy"))]

    vi, vp, vy, ti, tp_raw, ty, tf = [], [], [], [], [], [], []
    per_fold = []
    for f in done:
        a, b, c = load_run(f, "val", meta)
        vi.append(a)
        vp.append(b)
        vy.append(c)
        a, b, c = load_run(f, "test", meta)
        ti.append(a)
        tp_raw.append(b)
        ty.append(c)
        tf += [f] * len(a)
        info = json.load(open(os.path.join(WORK, "runs", f, "train_info.json")))
        per_fold.append({"fold": f, "test_pictures": len(c),
                         "accuracy": round(float((b.argmax(1) == c).mean()), 4),
                         "macro_f1": round(float(f1_score(c, b.argmax(1), average="macro")), 4),
                         "minutes_training": info["minutes_total"]})
    vp, vy = np.concatenate(vp), np.concatenate(vy)
    ti, tp_raw, ty, tf = np.concatenate(ti), np.concatenate(tp_raw), np.concatenate(ty), np.array(tf)
    pf = pd.DataFrame(per_fold)
    pf.to_csv(os.path.join(OUT, "per_fold.csv"), index=False)

    temp = fit_temperature(vp, vy)
    pv, tp = apply_temperature(vp, temp), apply_temperature(tp_raw, temp)
    pred, conf = tp.argmax(1), tp.max(1)
    curve = threshold_curve(pv, vy)
    ok = curve[curve.accuracy_answered >= TARGET]
    thr = max(float(ok.threshold.iloc[0]) if len(ok) else 0.9, MIN_THRESHOLD)
    answered = conf >= thr
    e_raw, _ = ece(tp_raw, ty)
    e_cal, rel = ece(tp, ty)

    acc = lambda a, b: float((a == b).mean())  # noqa: E731
    mf1 = lambda a, b: float(f1_score(a, b, average="macro", labels=range(n), zero_division=0))  # noqa: E731
    bal = lambda a, b: float(np.mean([(b[a == c] == c).mean() for c in np.unique(a)]))  # noqa: E731

    pr, rc, f1, sup = precision_recall_fscore_support(ty, pred, labels=range(n), zero_division=0)
    rows = []
    for c in range(n):
        rows.append({"label": L[c], "test_pictures": int(sup[c]),
                     "precision": round(pr[c], 3), "recall": round(rc[c], 3), "f1": round(f1[c], 3),
                     "recall_95": bootstrap(ty, pred, lambda a, b, c=c: (b[a == c] == c).mean() if (a == c).any() else np.nan),
                     "precision_95": bootstrap(ty, pred, lambda a, b, c=c: (a[b == c] == c).mean() if (b == c).any() else np.nan),
                     "auc_one_vs_rest": round(float(roc_auc_score(ty == c, tp[:, c])), 4)})
    per = pd.DataFrame(rows)
    per.to_csv(os.path.join(OUT, "per_class.csv"), index=False)
    cm = confusion_matrix(ty, pred, labels=range(n))

    # Mpox vs everything else: would the app flag an mpox photo?
    mp = L.index("Monkeypox")
    is_mp, said_mp = ty == mp, pred == mp
    mpox = {"sensitivity": round(float(said_mp[is_mp].mean()), 4),
            "specificity": round(float((~said_mp[~is_mp]).mean()), 4),
            "sensitivity_95": bootstrap(ty, pred, lambda a, b: (b[a == mp] == mp).mean()),
            "specificity_95": bootstrap(ty, pred, lambda a, b: (b[a != mp] != mp).mean())}
    # Sick vs Normal: does it notice a rash at all?
    nm = L.index("Normal")
    sick, said_sick = ty != nm, pred != nm
    rash = {"sensitivity": round(float(said_sick[sick].mean()), 4),
            "specificity": round(float((~said_sick[~sick]).mean()), 4)}
    src = meta.source.to_numpy()[ti]
    by_source = {s: round(acc(ty[src == s], pred[src == s]), 4) for s in np.unique(src)}

    metrics = {
        "folds": done,
        "test_pictures": int(len(ty)),
        "accuracy": round(acc(ty, pred), 4),
        "accuracy_95": bootstrap(ty, pred, acc),
        "accuracy_fold_mean": round(float(pf.accuracy.mean()), 4),
        "accuracy_fold_std": round(float(pf.accuracy.std(ddof=1)), 4) if len(pf) > 1 else 0.0,
        "macro_f1": round(mf1(ty, pred), 4),
        "macro_f1_95": bootstrap(ty, pred, mf1),
        "balanced_accuracy": round(bal(ty, pred), 4),
        "macro_auc": round(float(per.auc_one_vs_rest.mean()), 4),
        "accuracy_by_source": by_source,
        "mpox_vs_rest": mpox,
        "rash_vs_normal": rash,
        "temperature": temp,
        "ece_before": round(e_raw, 4),
        "ece_after": round(e_cal, 4),
        "threshold": thr,
        "threshold_target_val_accuracy": TARGET,
        "test_coverage_at_threshold": round(float(answered.mean()), 4),
        "test_accuracy_when_answered": round(acc(ty[answered], pred[answered]), 4),
        "test_mistakes_caught_by_threshold": round(float((~answered[pred != ty]).mean()), 4),
        "confusion_matrix": cm.tolist(),
    }

    # Naive split, for comparison (same model recipe, copies leak).
    nv = os.path.join(WORK, "runs", "naive", "test_probs.npy")
    if os.path.exists(nv):
        ni, np_, ny = load_run("naive", "test", meta)
        npred = np_.argmax(1)
        tr_groups = set(meta.group[splits.get(meta, "naive")["train"]])
        leak = np.array([g in tr_groups for g in meta.group.to_numpy()[ni]])
        metrics["naive"] = {
            "test_photos": int(len(ny)),
            "accuracy": round(acc(ny, npred), 4),
            "macro_f1": round(mf1(ny, npred), 4),
            "test_photos_with_copy_in_train": round(float(leak.mean()), 4),
            "accuracy_on_photos_with_copy": round(acc(ny[leak], npred[leak]), 4),
            "accuracy_on_photos_without_copy": round(acc(ny[~leak], npred[~leak]), 4),
            "photos_without_copy": int((~leak).sum()),
        }
    json.dump(metrics, open(os.path.join(OUT, "metrics.json"), "w"), indent=2)
    np.save(os.path.join(OUT, "oof_idx.npy"), ti)
    np.save(os.path.join(OUT, "oof_probs.npy"), tp)
    charts(metrics, per, pf, cm, curve, rel, L, tp, ty, ti, pred)
    print(json.dumps({k: v for k, v in metrics.items() if k != "confusion_matrix"}, indent=1))


def charts(metrics, per, pf, cm, curve, rel, L, tp, ty, ti, pred):
    colors = [cs.CLASS_COLORS[l] for l in L]
    n = len(L)

    # 1) Confusion matrix (counts + row %).
    mn = cm / cm.sum(1, keepdims=True)
    fig, ax = plt.subplots(figsize=(5.4, 4.4))
    ax.imshow(mn, cmap="Blues", vmin=0, vmax=1)
    for i in range(n):
        for j in range(n):
            ax.text(j, i, f"{mn[i, j] * 100:.0f}%\n({cm[i, j]})", ha="center", va="center", fontsize=8.5,
                    color="white" if mn[i, j] > 0.6 else cs.TEXT)
    ax.set_xticks(range(n), L)
    ax.set_yticks(range(n), L)
    ax.set_xlabel("model said")
    ax.set_ylabel("true class")
    ax.grid(False)
    ax.set_title("Confusion matrix, all 5 test folds (rows add up to 100%)")
    fig.savefig(os.path.join(OUT, "confusion.png"))
    plt.close(fig)

    # 2) Recall and precision per class with 95% ranges.
    fig, axes = plt.subplots(1, 2, figsize=(7.5, 2.6), sharey=True)
    yy = np.arange(n)[::-1]
    for ax, col, name in ((axes[0], "recall", "Recall: % of the class found"),
                          (axes[1], "precision", "Precision: % of answers right")):
        lo = [r[0] * 100 for r in per[f"{col}_95"]]
        hi = [r[1] * 100 for r in per[f"{col}_95"]]
        v = per[col] * 100
        ax.hlines(yy, lo, hi, color=colors, linewidth=2.5, alpha=0.45)
        ax.scatter(v, yy, s=60, c=colors, edgecolors="white", linewidths=1.5, zorder=3)
        for yi, vi_, h in zip(yy, v, hi):
            ax.text(h + 1.5, yi, f"{vi_:.0f}%", fontsize=7.5, color=cs.TEXT, va="center")
        ax.set_xlim(40, 112)
        ax.set_xticks(range(40, 101, 20))
        ax.set_title(name, fontsize=9.5)
        ax.grid(axis="y", visible=False)
    axes[0].set_yticks(yy, [f"{l} ({s})" for l, s in zip(per.label, per.test_pictures)])
    fig.supxlabel("%  (bar = 95% range from bootstrap; number of test pictures in brackets)",
                  fontsize=8, color=cs.MUTED, y=-0.04)
    fig.savefig(os.path.join(OUT, "per_class.png"))
    plt.close(fig)

    # 3) Accuracy per fold.
    fig, ax = plt.subplots(figsize=(7.5, 2.4))
    bars = ax.bar(pf.fold, pf.accuracy * 100, 0.55, color=cs.ACCENT)
    ax.bar_label(bars, labels=[f"{a * 100:.1f}%" for a in pf.accuracy], fontsize=8, color=cs.TEXT, padding=2)
    ax.axhline(metrics["accuracy"] * 100, color=cs.MUTED, lw=1, ls="--")
    ax.text(len(pf) - 0.5, metrics["accuracy"] * 100 + 1, f"all folds {metrics['accuracy'] * 100:.1f}%",
            fontsize=8, color=cs.MUTED, ha="right")
    ax.set_ylim(0, 105)
    ax.set_ylabel("test accuracy (%)")
    ax.grid(axis="x", visible=False)
    ax.set_title("Accuracy is similar on every fold")
    fig.savefig(os.path.join(OUT, "per_fold.png"))
    plt.close(fig)

    # 4) Threshold trade-off (validation).
    thr = metrics["threshold"]
    fig, ax = plt.subplots(figsize=(7.5, 3.2))
    ax.plot(curve.threshold * 100, curve.coverage * 100, color=cs.ACCENT, lw=2, label="pictures answered")
    ax.plot(curve.threshold * 100, curve.accuracy_answered * 100, color="#f47230", lw=2,
            label="answers that are right")
    ax.axvline(thr * 100, color=cs.MUTED, lw=1, ls="--")
    ax.text(thr * 100 + 1, 42, f'"Not sure" below {thr * 100:.0f}%', fontsize=8, color=cs.TEXT)
    ax.set_xlabel("confidence threshold (%), validation pictures")
    ax.set_ylabel("%")
    ax.set_ylim(30, 101)
    ax.legend(loc="lower left")
    ax.set_title("Answer less, be right more: choosing the threshold")
    fig.savefig(os.path.join(OUT, "threshold.png"))
    plt.close(fig)

    # 5) Calibration.
    fig, ax = plt.subplots(figsize=(5.0, 4.2))
    ax.plot([0, 100], [0, 100], color=cs.MUTED, lw=1, ls="--", label="perfect")
    ax.plot(rel.confidence * 100, rel.accuracy * 100, color=cs.GRID, lw=1.5, zorder=1)
    ax.scatter(rel.confidence * 100, rel.accuracy * 100, s=20 + 300 * rel["count"] / rel["count"].max(),
               color=cs.ACCENT, edgecolors="white", linewidths=1.5, zorder=3, label="model (dot size = pictures)")
    for _, r in rel.iterrows():
        ax.annotate(f"n={int(r['count'])}", (r.confidence * 100, r.accuracy * 100), fontsize=6.5,
                    color=cs.MUTED, xytext=(6, -10), textcoords="offset points")
    ax.set_xlabel("model's confidence (%)")
    ax.set_ylabel("actually right (%)")
    ax.set_xlim(0, 100)
    ax.set_ylim(0, 100)
    ax.legend(loc="upper left")
    ax.set_title(f"Calibration (ECE {metrics['ece_after'] * 100:.1f}%, was {metrics['ece_before'] * 100:.1f}%)")
    fig.savefig(os.path.join(OUT, "calibration.png"))
    plt.close(fig)

    # 6) Grouped vs naive split.
    if "naive" in metrics:
        nv = metrics["naive"]
        names = ["naive split\n(copies leak)", "naive: photos\nwith a copy in train",
                 "naive: photos\nwithout a copy", "grouped 5-fold\n(honest)"]
        vals = [nv["accuracy"], nv["accuracy_on_photos_with_copy"], nv["accuracy_on_photos_without_copy"],
                metrics["accuracy"]]
        fig, ax = plt.subplots(figsize=(7.5, 2.8))
        bars = ax.bar(names, np.array(vals) * 100, 0.55, color=[cs.BAD, cs.BAD, cs.MUTED, cs.GOOD])
        ax.bar_label(bars, labels=[f"{v * 100:.1f}%" for v in vals], fontsize=8.5, color=cs.TEXT, padding=2)
        ax.set_ylim(0, 108)
        ax.set_ylabel("test accuracy (%)")
        ax.grid(axis="x", visible=False)
        ax.set_title("Duplicates make a plain random split look better than it is")
        fig.savefig(os.path.join(OUT, "naive_vs_grouped.png"))
        plt.close(fig)

    # 7) Example mistakes.
    x = np.load(os.path.join(WORK, "images_224.npy"), mmap_mode="r")
    wrong = np.where(pred != ty)[0]
    pick = np.random.default_rng(0).choice(wrong, size=min(12, len(wrong)), replace=False)
    fig, axes = plt.subplots(3, 4, figsize=(7.5, 6.6))
    for ax in axes.ravel():
        ax.axis("off")
    for ax, i in zip(axes.ravel(), pick):
        ax.imshow(x[ti[i]])
        ax.set_title(f"is: {L[ty[i]]}\nsaid: {L[pred[i]]} ({min(99, round(tp[i].max() * 100))}%)",
                     fontsize=7, loc="center", fontweight="normal")
    fig.suptitle("Some test pictures the model got wrong", x=0.01, ha="left", fontweight="bold")
    fig.savefig(os.path.join(OUT, "mistakes.png"))
    plt.close(fig)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--split")
    ap.add_argument("--summary", action="store_true")
    args = ap.parse_args()
    if args.split:
        run_predictions(args.split)
    if args.summary:
        summary()


if __name__ == "__main__":
    main()
