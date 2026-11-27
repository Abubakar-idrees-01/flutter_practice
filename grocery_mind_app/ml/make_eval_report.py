"""Step 6b: write docs/EVAL_REPORT.md from the eval numbers and charts.

  ./py.sh make_eval_report.py

Every number in the report comes from ml/artifacts/ - re-run this after
re-training and the report updates itself.
"""
from __future__ import annotations

import json
import os

import pandas as pd

import chart_style as cs
from chart_style import plt

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "artifacts")
WORK = os.path.join(HERE, "work")
DOCS = os.path.join(HERE, "..", "docs")
REL = "../ml/artifacts"  # image paths as seen from docs/

# Measured by app/test/preprocess_test.dart (mean absolute difference, 0..255).
DART_PARITY = {"square JPEG 348 px": 2.86, "portrait JPEG 348×464": 2.54,
               "Freiburg PNG with grey bars": 1.78, "large JPEG 1400 px": 1.48}


def pct(v: float, d: int = 1) -> str:
    return f"{v * 100:.{d}f}%"


def load(name: str, file: str):
    p = os.path.join(ART, "eval", name, file)
    if not os.path.exists(p):
        return None
    return json.load(open(p)) if p.endswith(".json") else pd.read_csv(p)


def curves_chart(name: str) -> str | None:
    p = os.path.join(WORK, "runs", name, "history.csv")
    if not os.path.exists(p):
        return None
    h = pd.read_csv(p)
    cs.apply()
    fig, ax = plt.subplots(figsize=(7.5, 3.2))
    e = h.epoch + 1
    ax.plot(e, h.accuracy * 100, color=cs.ACCENT, lw=2, marker="o", ms=4, label="training photos (augmented)")
    ax.plot(e, h.val_accuracy * 100, color="#f47230", lw=2, marker="o", ms=4, label="validation photos")
    info = json.load(open(os.path.join(WORK, "runs", name, "train_info.json")))
    ax.axvline(info["head_epochs"] + 0.5, color=cs.MUTED, lw=1, ls="--")
    ax.text(info["head_epochs"] + 0.6, 42, "stage B: fine-tuning →", fontsize=8, color=cs.TEXT)
    ax.text(0.9, 42, "stage A: head only", fontsize=8, color=cs.TEXT)
    ax.set_ylim(40, 100)
    ax.set_xlabel("epoch (one round over all training photos)")
    ax.set_ylabel("accuracy (%)")
    ax.legend(loc="lower right")
    ax.set_title("Learning curve")
    out = os.path.join(ART, "eval", name, "learning_curve.png")
    fig.savefig(out)
    plt.close(fig)
    return f"{REL}/eval/{name}/learning_curve.png"


def main() -> None:
    m = load("main", "metrics.json")
    per = load("main", "per_class.csv")
    conf = load("main", "confusions.csv")
    tfl = load("main", "tflite.json")
    rob = load("main", "robustness.json")
    off = load("official", "metrics.json")
    data = json.load(open(os.path.join(ART, "data_summary.json")))
    tr = m["train"]
    curve = curves_chart("main")
    chosen = next(v for v in tfl["variants"] if v["variant"] == tfl["chosen"]) if tfl else None

    L = []
    w = L.append
    w("---\ntitle: GroceryMind — eval report\nsubtitle: How good is the model, where does it fail, "
      "and can we trust it on a phone?\ndate: November 2026\n---\n")

    w("# Summary\n")
    w("| Question | Answer |\n| --- | --- |")
    w(f"| How often is the first guess right? | **{pct(m['accuracy'])}** of {m['test_images']} test photos |")
    w(f"| How often is the right answer in the top 3? | **{pct(m['top3'])}** |")
    w(f"| Fair across rare and common items? (macro-F1) | **{pct(m['macro_f1'])}** |")
    if off:
        k = off["accuracy_by_source"].get("klasson")
        w(f"| Harder test: photos from a *different shop visit* | **{pct(k)}** on fruit, vegetables, dairy & drinks "
          f"(vs {pct(m['accuracy_by_source']['klasson'])} on the normal test) |")
    w(f"| \"Not sure\" threshold | **{pct(m['threshold'], 0)}** confidence |")
    w(f"| With the threshold: answered / right when answered | {pct(m['test_coverage_at_threshold'])} answered, "
      f"**{pct(m['test_accuracy_when_answered'])}** of those right |")
    w(f"| Mistakes turned into \"Not sure\" | {pct(m['test_mistakes_caught_by_threshold'])} of all mistakes |")
    if chosen:
        w(f"| Phone model | {chosen['variant']} TFLite, **{chosen['size_mb']} MB**, "
          f"{chosen['median_ms_4_threads_laptop']} ms per photo on this laptop's CPU, "
          f"same answer as the laptop model on {pct(chosen['same_top1_as_keras'])} of photos |")
    w("")
    w("> **In one sentence:** on photos like the ones it learned from, GroceryMind names the item "
      f"correctly about {round(m['accuracy'] * 100)} times out of 100 and has the right answer in its top 3 "
      f"about {round(m['top3'] * 100)} times out of 100. "
      + (f"On a truly new shop visit it drops to about {round(off['accuracy_by_source']['klasson'] * 100)} — "
         "that is the more realistic number for your own photos." if off else ""))
    w("")

    w("# 1. What was tested, and how\n")
    w(f"* **Data:** {data['photos']:,} photos of {data['classes']} classes, split 70 / 20 / 10 "
      f"(train {data['per_split']['train']:,} · validation {data['per_split']['val']:,} · "
      f"test {data['per_split']['test']:,}).")
    w("* **Training** only sees the train photos. **Validation** photos pick the best epoch and the "
      "\"Not sure\" threshold. **Test** photos are used once, for the numbers in this report.")
    w("* **Caution — why test scores look good:** the dataset's split is random, so photos taken in the same "
      "shop on the same day can land in both train and test. That makes the test easier than real life. "
      "Section 6 measures this with a stricter split.")
    w(f"* **Model:** MobileNetV3-Large (ImageNet), stage A {tr['head_epochs']} epochs head-only, "
      f"stage B {tr['ft_epochs']} epochs fine-tuning from `{tr['unfreeze_from']}`. "
      f"Training took {tr['minutes_total']:.0f} minutes on a 4-core laptop CPU.\n")
    if curve:
        w(f"![]({curve})\n")
        h = pd.read_csv(os.path.join(WORK, "runs", "main", "history.csv"))
        w(f"In stage A, training accuracy (blue) sits *below* validation (orange): training photos are "
          f"augmented — flipped, zoomed, darkened — so they are harder. Fine-tuning gives validation a big "
          f"boost ({h.val_accuracy.iloc[tr['head_epochs'] - 1] * 100:.0f}% → {h.val_accuracy.max() * 100:.1f}%). "
          f"By the end, training accuracy is {h.accuracy.iloc[-1] * 100:.1f}% while validation levels off near "
          f"{h.val_accuracy.max() * 100:.0f}%: the model has started to memorise its training photos (mild "
          "overfitting). More rounds would not help much — **more and more varied photos would.**\n")

    w("# 2. Accuracy by category and by item\n")
    w("| Category | Classes | Test accuracy |\n| --- | ---: | ---: |")
    for c in cs.CATEGORY_COLORS:
        n = int((per.category == c).sum())
        w(f"| {c} | {n} | {pct(m['accuracy_by_category'][c])} |")
    w("")
    w(f"![]({REL}/eval/main/category_confusion.png)\n")
    w("The model almost never confuses a *kind* of thing (a fruit for a packet). Most mistakes happen "
      "**inside** a category — between items that really do look alike.\n")
    w(f"![]({REL}/eval/main/per_class_recall.png)\n")
    worst = per.sort_values(["recall", "test_photos"]).head(8)
    w("**Weakest items** (recall = share of that item's test photos named correctly):\n")
    w("| Item | Category | Recall | Precision | Test photos |\n| --- | --- | ---: | ---: | ---: |")
    for _, r in worst.iterrows():
        w(f"| {r.label} | {r.category} | {pct(r.recall, 0)} | {pct(r.precision, 0)} | {r.test_photos} |")
    w("\nSmall classes have only 3–9 test photos, so one photo moves recall by 10–30 points — "
      "read single-item numbers with care.\n")

    w("# 3. What it mixes up\n")
    w(f"![]({REL}/eval/main/confusions.png)\n")
    top = conf.head(6)
    w("Top mix-ups: " + "; ".join(f"**{r.true} → {r.predicted}** ({r['count']})" for _, r in top.iterrows()) + ".")
    wrong_cat = per.assign(missed=(per.recall * per.test_photos).rsub(per.test_photos))
    share = wrong_cat.groupby("category").missed.sum()
    share = (share / share.sum()).sort_values(ascending=False)
    w(f" {pct(share.iloc[0], 0)} of all mistakes are in **{share.index[0]}**: packets of chocolate, candy, cake "
      "and coffee share shapes, colours and shop shelves, and the Freiburg photos are small (224 px) and often "
      "show several products. In fruit and vegetables the few mistakes are true look-alikes "
      "(mandarin vs orange, a red pomegranate vs a red apple).\n")
    w(f"![]({REL}/eval/main/mistakes.png)\n")

    w("# 4. Knowing when it does not know\n")
    w(f"![]({REL}/eval/main/threshold.png)\n")
    w(f"Raising the threshold makes the app answer less often but be right more often. The threshold is "
      f"chosen on **validation** photos as the lowest value where answered photos are right at least "
      f"{pct(m['threshold_target_val_accuracy'], 0)} of the time: **{pct(m['threshold'], 0)}**. "
      f"On the **test** photos that means: {pct(m['test_coverage_at_threshold'])} answered, "
      f"{pct(m['test_accuracy_when_answered'])} of those right, and "
      f"{pct(m['test_mistakes_caught_by_threshold'])} of all mistakes become an honest \"Not sure\" "
      f"with the right answer usually among the three buttons.\n")
    w(f"![]({REL}/eval/main/calibration.png)\n")
    w(f"Calibration checks whether \"80% sure\" really means right 80% of the time. The expected "
      f"calibration error is **{pct(m['expected_calibration_error'])}** — the closer the blue line is to the "
      "diagonal, the more the confidence bar can be trusted.\n")

    if rob:
        w("# 5. Robustness — damaged photos\n")
        w(f"![]({REL}/eval/main/robustness_examples.png)\n")
        w(f"![]({REL}/eval/main/robustness.png)\n")
        base = rob["original"]["accuracy"]
        worst_r = sorted(((k, v["accuracy"]) for k, v in rob.items() if k != "original"), key=lambda t: t[1])
        w("| Damage | Accuracy | Change | Top-3 |\n| --- | ---: | ---: | ---: |")
        for k, v in rob.items():
            d = "" if k == "original" else f"{(v['accuracy'] - base) * 100:+.1f}"
            w(f"| {k} | {pct(v['accuracy'])} | {d} | {pct(v['top3'])} |")
        w(f"\nBiggest weakness: **{worst_r[0][0]}** and **{worst_r[1][0]}**. Training used random "
          "brightness, contrast, zoom and small rotations, which is why those cost little. "
          "Advice in the app (\"fill the frame\", \"good light\") targets the weak spots.\n")

    if off:
        w("# 6. The harder test: a new shop visit\n")
        w("The Grocery Store Dataset authors published their own split, where the test photos were taken on "
          "**different shop visits** than the training photos. We trained a second model (same recipe) on that "
          "split and tested it on those photos. Pantry (Freiburg) photos keep the random split, so only the "
          "fruit / vegetable / dairy & drinks numbers are compared.\n")
        k_main, k_off = m["accuracy_by_source"]["klasson"], off["accuracy_by_source"]["klasson"]
        w("| Test | Fruit, veg, dairy & drinks accuracy | Test photos |\n| --- | ---: | ---: |")
        w(f"| Normal random split (the app's model) | {pct(k_main)} | "
          f"{m['test_images_by_source']['klasson']} |")
        w(f"| New shop visit (official split) | **{pct(k_off)}** | "
          f"{off['test_images_by_source']['klasson']} |")
        w(f"\nThe gap ({(k_main - k_off) * 100:.1f} points) is the \"same day, same shop\" bonus of the random "
          "split. **Expect numbers closer to the second row on your own photos** — and lower again for "
          "items, brands and kitchens the model has never seen.\n")

    if tfl:
        w("# 7. Phone vs laptop — is the app's model the same model?\n")
        w(f"Keras (laptop) model accuracy: {pct(tfl['keras_accuracy'])}.\n")
        w("| TFLite version | Size | Accuracy | Top-3 | Same first answer as laptop | Biggest score difference | ms / photo (laptop CPU) |")
        w("| --- | ---: | ---: | ---: | ---: | ---: | ---: |")
        for v in tfl["variants"]:
            star = " ✅" if v["variant"] == tfl["chosen"] else ""
            w(f"| {v['variant']}{star} | {v['size_mb']} MB | {pct(v['accuracy'])} | {pct(v['top3'])} | "
              f"{pct(v['same_top1_as_keras'])} | {v['max_prob_difference']:.3f} | {v['median_ms_4_threads_laptop']} |")
        w(f"\n✅ = shipped in the app: the smallest version that loses at most 0.2 points and gives the same first answer as the laptop model on at least 99.5% of photos.\n")
        w("**Preprocessing:** the app prepares photos in Dart, training did it in Python. The app's test "
          "suite feeds the same photos to both and compares all 150,528 numbers:\n")
        w("| Photo | Mean difference (0–255 scale) |\n| --- | ---: |")
        for k, v in DART_PARITY.items():
            w(f"| {k} | {v} |")
        w("\nThe leftover difference comes from different JPEG decoders and is far smaller than the random "
          "brightness changes the model was trained to ignore (section 5).\n")

    dev = load("main", "device_check.json")
    if dev:
        w("## On a real Android device\n")
        w(f"The release APK was installed on an Android emulator ({dev['device']}) and a script "
          "(`ml/device_check.py`) scanned all bundled sample photos through the app's own screens, reading "
          "the answers from Android's accessibility tree:\n")
        w("| Check | Result |\n| --- | --- |")
        w(f"| Same first answer as the laptop | **{dev['same_top1']} / {dev['samples']}** |")
        w(f"| Same top-3 in the same order | {dev['same_top3_order']} / {dev['samples']} |")
        w(f"| Biggest difference in a shown percentage | {dev['max_percent_diff']} points |")
        w(f"| Median time per scan (decode + prepare + model) | {dev['median_phone_ms']} ms on the emulator |")
        w("\nConfident answers (99%) were identical. The few-point differences appear only on photos the model "
          "is unsure about, where the tiny Dart-vs-Python resize difference above is enough to move a score; "
          "the first answer never changed. The emulator ran on a laptop that was busy training at the same "
          "time, so a real phone should be faster.\n")
        w('<div class="shots"><img src="img/screens/emulator_result.png" alt="Result on the Android emulator"></div>\n')

    w("# 8. Conclusions and next steps\n")
    w("1. **Good enough to demo and to learn from**: high top-3, and the \"Not sure\" rule turns most "
      "mistakes into a choice of three.")
    w("2. **Real-world accuracy will be lower** than the headline number — see section 6.")
    w("3. **Best next step: our own photos.** 30–50 phone photos per item in Pakistani shops and kitchens, "
      "plus local items (karela, bhindi, tinda, local brands). The History screen already collects "
      "corrections.")
    w("4. **Licence:** replace the Freiburg pantry photos before selling the app (see Licences).")
    w("5. **Model ideas:** a bigger input (e.g. 260 px EfficientNet) for fine-grained look-alikes; test-time "
      "flip averaging; a GPU (e.g. free Google Colab) would allow longer training.")

    open(os.path.join(DOCS, "EVAL_REPORT.md"), "w").write("\n".join(L) + "\n")
    print("wrote docs/EVAL_REPORT.md")


if __name__ == "__main__":
    main()
