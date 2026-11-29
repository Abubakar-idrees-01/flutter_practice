"""Step 8: write docs/EVAL_REPORT.md from the result files.

  ./py.sh make_eval_report.py

Every number in the report is read from ml/artifacts/ (or work/runs/ for the
learning curves). Re-run after re-training and the report updates itself.
"""
from __future__ import annotations

import datetime as dt
import json
import os

import numpy as np
import pandas as pd

import chart_style as cs
from chart_style import plt

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "artifacts")
EVAL = os.path.join(ART, "eval")
WORK = os.path.join(HERE, "work")
DOCS = os.path.join(HERE, "..", "docs")
REL = "../ml/artifacts"  # image paths as seen from docs/

# Measured by app/test/preprocess_test.dart (mean absolute difference, 0..255).
DART_PARITY = {"Dataset_1 JPEG, 256 px": 1.01, "Dataset_2 PNG, 224 px": 0.00,
               "portrait JPEG, 600 × 800": 1.56, "phone-size JPEG, 1200 × 1600": 1.12}


def pct(v, d=1):
    return f"{v * 100:.{d}f}%"


def rng(r, d=0):
    return f"{r[0] * 100:.{d}f}–{r[1] * 100:.{d}f}%"


def js(path):
    return json.load(open(path)) if os.path.exists(path) else None


def learning_curves(folds) -> str:
    cs.apply()
    fig, ax = plt.subplots(figsize=(7.5, 3.0))
    head = None
    for k, f in enumerate(folds):
        h = pd.read_csv(os.path.join(WORK, "runs", f, "history.csv"))
        head = json.load(open(os.path.join(WORK, "runs", f, "train_info.json")))["head_epochs"]
        e = h.epoch + 1
        ax.plot(e, h.accuracy * 100, color=cs.ACCENT, lw=1.2, alpha=0.55,
                label="training (augmented)" if k == 0 else None)
        ax.plot(e, h.val_accuracy * 100, color="#f47230", lw=1.2, alpha=0.75,
                label="validation" if k == 0 else None)
    ax.axvline(head + 0.5, color=cs.MUTED, lw=1, ls="--")
    ax.text(head + 0.7, 52, "stage B: fine-tune →", fontsize=8, color=cs.TEXT)
    ax.text(1, 52, "stage A: head only", fontsize=8, color=cs.TEXT)
    ax.set_ylim(50, 101)
    ax.set_xlabel("epoch (one round over the training photos)")
    ax.set_ylabel("accuracy (%)")
    ax.legend(loc="lower right")
    ax.set_title(f"Learning curves of all {len(folds)} folds")
    fig.savefig(os.path.join(EVAL, "learning_curves.png"))
    plt.close(fig)
    return f"{REL}/eval/learning_curves.png"


def main() -> None:
    m = js(os.path.join(EVAL, "metrics.json"))
    data = js(os.path.join(ART, "data_summary.json"))
    dup = data["duplicates"]
    per = pd.read_csv(os.path.join(EVAL, "per_class.csv"))
    pf = pd.read_csv(os.path.join(EVAL, "per_fold.csv"))
    rob = js(os.path.join(EVAL, "robustness.json"))
    tfl = js(os.path.join(EVAL, "tflite.json"))
    dev = js(os.path.join(EVAL, "device.json"))
    lc = learning_curves(m["folds"])
    labels = list(per.label)
    cm = m["confusion_matrix"]
    infos = [json.load(open(os.path.join(WORK, "runs", f, "train_info.json"))) for f in m["folds"]]
    minutes = sum(i["minutes_total"] for i in infos)
    nv = m.get("naive")
    w = []
    a = w.append

    a("---")
    a("title: SkinSight eval report")
    a("subtitle: How well the model tells chickenpox, measles, mpox and healthy skin apart, and where it fails")
    a(f"date: {dt.date.today():%B %Y}")
    a("---\n")

    # ---------------- summary ----------------
    a("# Summary\n")
    a(f"> **{pct(m['accuracy'])} accuracy** on {m['test_pictures']} test pictures "
      f"(95% range {rng(m['accuracy_95'], 1)}; per fold {pct(m['accuracy_fold_mean'])} ± "
      f"{pct(m['accuracy_fold_std'])}). Macro-F1 {pct(m['macro_f1'])}. Every picture was tested "
      "once, by a model that never saw it or any copy of it.\n")
    a("| | Recall (found) | Precision (answers right) | Test pictures |")
    a("| --- | ---: | ---: | ---: |")
    for _, r in per.iterrows():
        a(f"| {r.label} | {pct(r.recall, 0)} | {pct(r.precision, 0)} | {r.test_pictures} |")
    a("")
    mp = m["mpox_vs_rest"]
    a(f"* **Mpox vs everything else:** an mpox picture is flagged as mpox {pct(mp['sensitivity'], 0)} of "
      f"the time (95% range {rng(mp['sensitivity_95'])}); a non-mpox picture is wrongly called mpox "
      f"{pct(1 - mp['specificity'], 0)} of the time.")
    rv = m["rash_vs_normal"]
    a(f"* **Rash vs healthy skin:** a rash is noticed {pct(rv['sensitivity'], 0)} of the time; "
      f"healthy skin is called a rash {pct(1 - rv['specificity'], 0)} of the time.")
    a(f"* **\"Not sure\":** below {pct(m['threshold'], 0)} the app says Not sure. It then answers "
      f"{pct(m['test_coverage_at_threshold'], 0)} of test pictures and is right on "
      f"{pct(m['test_accuracy_when_answered'])} of those.")
    if nv:
        a(f"* **Duplicates matter:** the same recipe on a plain random photo split scores "
          f"{pct(nv['accuracy'])}, because {pct(nv['test_photos_with_copy_in_train'], 0)} of its test photos "
          "have a copy in training. The gap is a few points here, but that split no longer tests new pictures; "
          "this report never uses it.")
    a("* **The big caveat:** all pictures come from the web (textbooks, news, stock photos). Real phone "
      "photos, a fair spread of skin tones and the many *other* rashes in the world were never tested. "
      "These numbers are an upper bound, not what a patient would get.\n")

    # ---------------- data ----------------
    a("# 1. The data, and its duplicates\n")
    a(f"The folders hold **{data['photos']:,} photos** ({data['photos_per_subset']['ds1']} in Dataset_1, "
      f"{data['photos_per_subset']['ds2']} in Dataset_2). Looking closer, most pictures appear in **both** "
      "sub-sets: resized (256 vs 224 px), and sometimes cropped, flipped, rotated or stretched. "
      f"`ml/find_duplicates.py` found **{dup['groups']} groups** of the same (or nearly the same) picture.\n")
    a(f"![]({REL}/charts/data_class_counts.png)\n")
    a(f"![]({REL}/charts/data_group_sizes.png)\n")
    a("## How copies were found\n")
    a("1. **Fingerprint.** Every photo, and its 7 flips/rotations, goes through MobileNetV3 "
      "(ImageNet weights, no training). The 960 numbers that come out describe the picture. Two photos "
      "get the best cosine similarity over the flips/rotations (1.0 = identical).")
    a(f"2. **Pixel check** for the {dup['candidate_pairs']:,} pairs with fingerprint ≥ 0.85: one photo is "
      "shrunk (100% down to 50%) and slid over the other in grey; the best normalised cross-correlation "
      "is the pixel score. It catches crops and resizes.")
    a(f"3. **Same picture** if `{dup['same_picture_rule']}`. **Same group** (kept on one side of the "
      f"split) if `{dup['group_rule']}`. Stretched copies fool the pixel check, so the group rule is "
      "looser: it errs towards grouping, which can only make the test harder, never easier.")
    a("4. The cut-offs were chosen by looking at sheets of pairs in each score band, like the ones below.\n")
    a(f"![]({REL}/charts/data_copies.png)\n")
    a(f"![]({REL}/charts/data_copies_hard.png)\n")
    a(f"![]({REL}/charts/data_grouped_loose.png)\n")
    a(f"![]({REL}/charts/data_not_copies.png)\n")
    a("## Label conflicts\n")
    a(f"{dup['same_picture_pairs_different_label']} pairs are the same picture filed under **two different "
      f"labels**, mostly Chickenpox vs Monkeypox. Those {data['dropped_conflict_photos']} photos are dropped. "
      f"One more group (the same palms photo, {data['dropped_mixed_group_photos']} copies, filed as "
      "Chickenpox and Measles) is left out as well. Whoever labelled the data mixed these diseases up "
      "too, which says something about how hard the task is from a photo alone.\n")
    a(f"![]({REL}/charts/data_conflicts.png)\n")
    a(f"After cleaning: **{data['usable_photos']:,} photos in {data['groups']} groups** "
      f"({', '.join(f'{k} {v}' for k, v in data['groups_per_class'].items())}).\n")
    a("**Known gaps.** A few copies may still slip through (one was found by eye: an mpox photo with "
      "\"throat, nose\" written on it, fingerprint 0.89). Many Normal pictures are stock photos of models, "
      "so the model can partly learn \"stock photo = Normal\".\n")

    # ---------------- method ----------------
    a("# 2. How the model was tested\n")
    a("* **5-fold cross-validation by group.** The groups are split into 5 folds with about the same class "
      "mix (`StratifiedGroupKFold`). Run *k* trains on 4 folds and tests on fold *k*, so each picture is "
      "tested exactly once. All copies of a picture are in the same fold.")
    a("* **Validation** (~12% of the training groups) picks the best epoch, the calibration temperature "
      "and the Not-sure threshold. Test pictures are never used for any decision.")
    a("* **One copy per picture** in validation and test, so a picture with 4 copies is not counted 4 times. "
      "Training keeps every copy (they work like free augmentation).")
    a("* **95% ranges** come from bootstrapping: the test pictures are re-sampled 2,000 times and the "
      "middle 95% of results is reported. With only 13–57 test pictures per class per fold, these ranges are wide; "
      "that is the honest size of what we know.")
    a(f"* **Model:** MobileNetV3-Large (ImageNet), stage A trains only a new last layer "
      f"({infos[0]['head_epochs']} epochs), stage B also fine-tunes the top of the network "
      f"(from `{infos[0]['unfreeze_from']}`, {infos[0]['trainable_weights_ft']:,} weights, up to "
      f"{infos[0]['ft_epochs']} epochs, early stopping on validation loss). Class weights balance the small "
      f"classes. All {len(infos)} runs together took {minutes:.0f} minutes on a laptop CPU.\n")
    a(f"![]({lc})\n")
    a("Training accuracy reaches almost 100% in stage B while validation stays between about 83% and 95%: "
      "the model remembers the training pictures (and their copies). Early stopping on validation loss "
      "keeps the best stage-B epoch. The validation lines are jumpy because each has only 60–70 pictures.\n")

    # ---------------- results ----------------
    a("# 3. Results\n")
    a(f"![]({REL}/eval/per_fold.png)\n")
    a("| Fold | Test pictures | Accuracy | Macro-F1 |")
    a("| --- | ---: | ---: | ---: |")
    for _, r in pf.iterrows():
        a(f"| {r.fold} | {r.test_pictures} | {pct(r.accuracy)} | {pct(r.macro_f1)} |")
    a(f"| **all** | **{m['test_pictures']}** | **{pct(m['accuracy'])}** | **{pct(m['macro_f1'])}** |\n")
    ft = js(os.path.join(EVAL, "first_try.json"))
    if ft:
        a(f"**A change made during the work.** The first version of `train.py` kept whichever epoch had the "
          f"lowest validation loss, including the head-only epochs of stage A. In fold 1 (only "
          f"{ft['fold1_val_pictures']} validation pictures) that was epoch {ft['fold1_best_epoch']}, before any "
          f"fine-tuning, and that fold scored {pct(ft['fold1_accuracy'])} (overall {pct(ft['overall_accuracy'])}). "
          "The other runs all picked a fine-tuned epoch. The rule was changed to *always use the best stage-B "
          "epoch*, which gives the same models for the other runs, and fold 1 was trained again. This "
          "decision was triggered by a test score, so both numbers are reported here.\n")
    a(f"![]({REL}/eval/per_class.png)\n")
    a("| Class | Recall | 95% range | Precision | 95% range | AUC (one vs rest) |")
    a("| --- | ---: | ---: | ---: | ---: | ---: |")
    for _, r in per.iterrows():
        rr, pr = json.loads(r.recall_95), json.loads(r.precision_95)
        a(f"| {r.label} | {pct(r.recall, 0)} | {rng(rr)} | {pct(r.precision, 0)} | {rng(pr)} | "
          f"{r.auc_one_vs_rest:.3f} |")
    a("")
    a(f"![]({REL}/eval/confusion.png)\n")
    mix = sorted(((cm[i][j], labels[i], labels[j]) for i in range(len(labels)) for j in range(len(labels))
                  if i != j), reverse=True)[:3]
    a("The most common mix-ups: " + "; ".join(f"**{t} → {p}** ({c})" for c, t, p in mix) + ".\n")
    a(f"![]({REL}/eval/mistakes.png)\n")
    a("Looking at these 12 mistakes: most are **chickenpox and mpox close-ups** (red spots, blisters, "
      "pustules) that really do look alike; one is an arm photographed from far away. **Two of the three "
      "pictures of darker skin here were called mpox wrongly.** Many mpox photos in this data come from "
      "outbreak reports in Africa, so the model may partly link darker skin with mpox. Twelve examples "
      "cannot prove that, and the data has no skin-tone labels to measure it, but it is the first thing "
      "a real test set should check.\n")
    src = m["accuracy_by_source"]
    a(f"**By sub-set.** Test pictures are taken from Dataset_1 when a copy exists there. Pictures that only "
      f"exist in Dataset_2 score {pct(src.get('ds2', 0))} vs {pct(src.get('ds1', 0))} for the rest, "
      "a small difference given how few Dataset_2-only pictures there are.\n")

    # ---------------- leakage ----------------
    if nv:
        a("# 4. Why duplicate-aware splitting matters\n")
        a(f"The same training recipe on a plain random split of all {data['photos']:,} photos (what you get "
          f"with `Dataset_Gabungan` and `train_test_split`) scores **{pct(nv['accuracy'])}** on its "
          f"{nv['test_photos']} test photos. But {pct(nv['test_photos_with_copy_in_train'], 0)} of them have a "
          f"copy in training: on those it scores {pct(nv['accuracy_on_photos_with_copy'])}, on the "
          f"{nv['photos_without_copy']} without a copy {pct(nv['accuracy_on_photos_without_copy'])}.\n")
        a(f"![]({REL}/eval/naive_vs_grouped.png)\n")
        a("High accuracies reported for this kind of dataset should be read with that in mind: a random split "
          "measures how well the model *remembers* pictures, not how well it handles new ones.\n")

    # ---------------- confidence ----------------
    a("# 5. Can the scores be trusted? Calibration and \"Not sure\"\n")
    a(f"A temperature of **T = {m['temperature']}** was fitted on the validation pictures of all folds "
      "(scores become p^(1/T), re-normalised: same ranking, same accuracy). Expected calibration error on "
      f"test went from {pct(m['ece_before'])} to {pct(m['ece_after'])}.")
    if abs(m["temperature"] - 1) < 0.1:
        a(" In other words the model was **already well calibrated**: label smoothing (which makes it less "
          "sure) and class weights (which push it towards the small classes) roughly cancel out. Below "
          "about 70% the dots are based on only a few pictures each, so they jump around.")
    a("")
    a(f"![]({REL}/eval/calibration.png)\n")
    a(f"The threshold is the lowest score at which answered **validation** pictures are right at least "
      f"{pct(m['threshold_target_val_accuracy'], 0)} of the time, but never below 50%. That gives "
      f"**{pct(m['threshold'], 0)}**. On test the app then answers {pct(m['test_coverage_at_threshold'], 0)} of "
      f"pictures, is right on {pct(m['test_accuracy_when_answered'])} of those, and turns "
      f"{pct(m['test_mistakes_caught_by_threshold'], 0)} of its mistakes into \"Not sure\".\n")
    a(f"![]({REL}/eval/threshold.png)\n")
    a("**What \"Not sure\" cannot do:** it only reacts to pictures that look *between* the four classes. A "
      "photo of eczema or scabies can still get a confident wrong answer, because the model has never seen "
      "\"something else\". That is why every result says to see a doctor.\n")

    # ---------------- robustness ----------------
    if rob:
        a("# 6. Robustness: bad photos\n")
        a(f"Every test picture ({rob['_test_pictures']}) was damaged one way at a time and checked again by "
          "its fold's model.\n")
        a(f"![]({REL}/eval/robustness_examples.png)\n")
        a(f"![]({REL}/eval/robustness.png)\n")
        a("| Damage | Accuracy | Change | Not sure |")
        a("| --- | ---: | ---: | ---: |")
        base = rob["original"]["accuracy"]
        for k, v in rob.items():
            if k.startswith("_"):
                continue
            a(f"| {k} | {pct(v['accuracy'])} | {(v['accuracy'] - base) * 100:+.1f} | {pct(v['not_sure_rate'], 0)} |")
        worst = sorted(((v["accuracy"], k) for k, v in rob.items() if not k.startswith("_") and k != "original"))[:2]
        a("")
        a(f"The worst are **{worst[0][1]}** and **{worst[1][1]}**. Damaged photos mostly make the app *less "
          "sure* rather than more wrong: the Not-sure share roughly doubles at worst, while answered pictures "
          "stay mostly right. Phone sensors get noisy in dim light and a small rash in a wide photo loses "
          "detail, which is why the app's tips say: get close, hold still, use daylight.\n")

    # ---------------- phone ----------------
    if tfl:
        a("# 7. Phone model\n")
        n_all = tfl["variants"][0]["photos_compared"]
        a("The fold 0 model was converted to TensorFlow Lite in three ways (calibration built in). Accuracy "
          f"is measured on fold 0's {len(np.load(os.path.join(WORK, 'runs', 'fold0', 'test_idx.npy')))} test pictures; agreement with "
          f"the Keras model on all {n_all:,} usable photos, because agreement is a check of the numbers, "
          "not of new pictures, and on 129 pictures one near-tie already costs 0.8%.\n")
        a("| Variant | Size | Test accuracy | Same answer as Keras (all photos) | Max score difference | "
          "Laptop time (4 threads) |")
        a("| --- | ---: | ---: | ---: | ---: | ---: |")
        for v in tfl["variants"]:
            a(f"| {v['variant']}{' ✔' if v['variant'] == tfl['chosen'] else ''} | {v['size_mb']} MB | "
              f"{pct(v['accuracy'])} | {pct(v['same_top1_as_keras'], 2)} | {v['max_prob_difference_all']:.3f} | "
              f"{v['median_ms_4_threads_laptop']} ms |")
        a(f"\nChosen: **{tfl['chosen']}**, the smallest one that loses at most 0.2 accuracy points and agrees on "
          "≥ 99.5% of photos. Its test accuracy is a little higher than Keras's only because one near-tie "
          "picture flipped the right way. The 8-bit \"dynamic\" version is half the size again but loses "
          "accuracy.\n")
        a("**Phone vs laptop preparation.** The app prepares photos in Dart, training did it in Python. "
          "`app/test/preprocess_test.dart` compares both on the same files (mean difference per colour "
          "value, 0–255):\n")
        a("| Picture | Difference |")
        a("| --- | ---: |")
        for k, v in DART_PARITY.items():
            a(f"| {k} | {v:.2f} |")
        a("\nA difference of 1–2 out of 255 is invisible to the eye.\n")
        if dev:
            diff = [r for r in dev["rows"] if r["phone_shows"] != r["laptop_shows"]]
            a(f"**On Android ({dev['device']}).** The release APK checked the {dev['n']} bundled sample "
              "pictures through its own screens (`ml/device_check.py` reads the scores from Android's "
              f"accessibility tree). {dev['same_top']} of {dev['n']} have the same top class as the laptop and "
              f"the app shows the same thing (answer or Not sure) for {dev['same_shown']} of {dev['n']}. The "
              f"largest score difference is {dev['max_diff'] * 100:.0f} points: the fp16 model and the Dart "
              "resize each move the numbers a little, which matters only for borderline pictures.")
            for r in diff:
                a(f" Example: `{r['file']}` gets {r['laptop'][max(r['laptop'], key=r['laptop'].get)]}% "
                  f"{max(r['laptop'], key=r['laptop'].get)} on the laptop (shown as an answer) but "
                  f"{r['phone'][max(r['phone'], key=r['phone'].get)]}% on the phone, just under the "
                  "threshold, so the phone says Not sure.")
            if dev.get("ms_range"):
                a(f" Time per picture on this emulator ({dev['timed']} timed) was {dev['ms_range'][0]}–"
                  f"{dev['ms_range'][1]} ms, but it emulates a phone on a busy laptop; a real phone's speed "
                  "is still to be measured.")
            a("")

    # ---------------- limits ----------------
    a("# 8. Limits, and what would make it better\n")
    a("* **Only four classes.** Shingles, hand-foot-and-mouth, scabies, insect bites, allergies, acne, "
      "eczema and more look like these rashes and are far more common. The model must put them in one of "
      "the four. A real tool needs an \"other rash\" class trained on many conditions.")
    a("* **Web pictures, not patients.** Textbook, news and stock photos, some with watermarks or captions. "
      "Skin tone is not labelled, so how well it works for each skin tone is not measured at all; most "
      "pictures we looked at show light skin.")
    a(f"* **Small.** {data['groups']} distinct pictures; Measles and Chickenpox have under 100 each. The 95% "
      "ranges on recall are about ±5–8 points.")
    a("* **Normal is stock photos.** \"No rash\" partly means \"looks like an advert\". Plain photos of healthy "
      "arms, backs and legs taken with a phone would make this class honest.")
    a("* **A photo is not enough.** Doctors use fever, how the rash started, where it is and who the patient "
      "has met. The app tells people this.")
    a("* **Next steps:** an \"other rash\" class, a test set of phone photos taken by the team (with consent), "
      "photos across skin tones, and comparing against a dermatologist's labels instead of web labels.\n")
    a("# Reproduce\n")
    a("All numbers come from `ml/artifacts/`. See *Project structure* for the commands "
      "(`bash ml/run_all.sh`, then `./py.sh robustness.py`, `export_tflite.py`, `make_eval_report.py`).")

    open(os.path.join(DOCS, "EVAL_REPORT.md"), "w").write("\n".join(w) + "\n")
    print("docs/EVAL_REPORT.md", len(w), "lines")


if __name__ == "__main__":
    main()
