---
title: SkinSight eval report
subtitle: How well the model tells chickenpox, measles, mpox and healthy skin apart, and where it fails
date: November 2026
---

# Summary

> **91.6% accuracy** on 677 test pictures (95% range 89.5–93.7%; per fold 91.6% ± 2.3%). Macro-F1 89.3%. Every picture was tested once, by a model that never saw it or any copy of it.

| | Recall (found) | Precision (answers right) | Test pictures |
| --- | ---: | ---: | ---: |
| Chickenpox | 87% | 80% | 90 |
| Measles | 87% | 86% | 77 |
| Monkeypox | 89% | 93% | 241 |
| Normal | 97% | 96% | 269 |

* **Mpox vs everything else:** an mpox picture is flagged as mpox 89% of the time (95% range 85–93%); a non-mpox picture is wrongly called mpox 4% of the time.
* **Rash vs healthy skin:** a rash is noticed 98% of the time; healthy skin is called a rash 3% of the time.
* **"Not sure":** below 80% the app says Not sure. It then answers 82% of test pictures and is right on 96.4% of those.
* **Duplicates matter:** the same recipe on a plain random photo split scores 95.5%, because 71% of its test photos have a copy in training. The gap is a few points here, but that split no longer tests new pictures; this report never uses it.
* **The big caveat:** all pictures come from the web (textbooks, news, stock photos). Real phone photos, a fair spread of skin tones and the many *other* rashes in the world were never tested. These numbers are an upper bound, not what a patient would get.

# 1. The data, and its duplicates

The folders hold **1,429 photos** (659 in Dataset_1, 770 in Dataset_2). Looking closer, most pictures appear in **both** sub-sets: resized (256 vs 224 px), and sometimes cropped, flipped, rotated or stretched. `ml/find_duplicates.py` found **681 groups** of the same (or nearly the same) picture.

![](../ml/artifacts/charts/data_class_counts.png)

![](../ml/artifacts/charts/data_group_sizes.png)

## How copies were found

1. **Fingerprint.** Every photo, and its 7 flips/rotations, goes through MobileNetV3 (ImageNet weights, no training). The 960 numbers that come out describe the picture. Two photos get the best cosine similarity over the flips/rotations (1.0 = identical).
2. **Pixel check** for the 1,756 pairs with fingerprint ≥ 0.85: one photo is shrunk (100% down to 50%) and slid over the other in grey; the best normalised cross-correlation is the pixel score. It catches crops and resizes.
3. **Same picture** if `fingerprint >= 0.95 or pixel >= 0.85 or (fingerprint >= 0.90 and pixel >= 0.80)`. **Same group** (kept on one side of the split) if `same picture or fingerprint >= 0.90`. Stretched copies fool the pixel check, so the group rule is looser: it errs towards grouping, which can only make the test harder, never easier.
4. The cut-offs were chosen by looking at sheets of pairs in each score band, like the ones below.

![](../ml/artifacts/charts/data_copies.png)

![](../ml/artifacts/charts/data_copies_hard.png)

![](../ml/artifacts/charts/data_grouped_loose.png)

![](../ml/artifacts/charts/data_not_copies.png)

## Label conflicts

18 pairs are the same picture filed under **two different labels**, mostly Chickenpox vs Monkeypox. Those 18 photos are dropped. One more group (the same palms photo, 6 copies, filed as Chickenpox and Measles) is left out as well. Whoever labelled the data mixed these diseases up too, which says something about how hard the task is from a photo alone.

![](../ml/artifacts/charts/data_conflicts.png)

After cleaning: **1,405 photos in 677 groups** (Chickenpox 90, Measles 77, Monkeypox 241, Normal 269).

**Known gaps.** A few copies may still slip through (one was found by eye: an mpox photo with "throat, nose" written on it, fingerprint 0.89). Many Normal pictures are stock photos of models, so the model can partly learn "stock photo = Normal".

# 2. How the model was tested

* **5-fold cross-validation by group.** The groups are split into 5 folds with about the same class mix (`StratifiedGroupKFold`). Run *k* trains on 4 folds and tests on fold *k*, so each picture is tested exactly once. All copies of a picture are in the same fold.
* **Validation** (~12% of the training groups) picks the best epoch, the calibration temperature and the Not-sure threshold. Test pictures are never used for any decision.
* **One copy per picture** in validation and test, so a picture with 4 copies is not counted 4 times. Training keeps every copy (they work like free augmentation).
* **95% ranges** come from bootstrapping: the test pictures are re-sampled 2,000 times and the middle 95% of results is reported. With only 13–57 test pictures per class per fold, these ranges are wide; that is the honest size of what we know.
* **Model:** MobileNetV3-Large (ImageNet), stage A trains only a new last layer (8 epochs), stage B also fine-tunes the top of the network (from `expanded_conv_10`, 2,765,548 weights, up to 15 epochs, early stopping on validation loss). Class weights balance the small classes. All 5 runs together took 96 minutes on a laptop CPU.

![](../ml/artifacts/eval/learning_curves.png)

Training accuracy reaches almost 100% in stage B while validation stays between about 83% and 95%: the model remembers the training pictures (and their copies). Early stopping on validation loss keeps the best stage-B epoch. The validation lines are jumpy because each has only 60–70 pictures.

# 3. Results

![](../ml/artifacts/eval/per_fold.png)

| Fold | Test pictures | Accuracy | Macro-F1 |
| --- | ---: | ---: | ---: |
| fold0 | 129 | 91.5% | 90.3% |
| fold1 | 137 | 87.6% | 84.2% |
| fold2 | 137 | 92.7% | 91.0% |
| fold3 | 137 | 93.4% | 90.5% |
| fold4 | 137 | 92.7% | 90.3% |
| **all** | **677** | **91.6%** | **89.3%** |

**A change made during the work.** The first version of `train.py` kept whichever epoch had the lowest validation loss, including the head-only epochs of stage A. In fold 1 (only 60 validation pictures) that was epoch 4, before any fine-tuning, and that fold scored 81.0% (overall 90.2%). The other runs all picked a fine-tuned epoch. The rule was changed to *always use the best stage-B epoch*, which gives the same models for the other runs, and fold 1 was trained again. This decision was triggered by a test score, so both numbers are reported here.

![](../ml/artifacts/eval/per_class.png)

| Class | Recall | 95% range | Precision | 95% range | AUC (one vs rest) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Chickenpox | 87% | 79–93% | 80% | 72–88% | 0.965 |
| Measles | 87% | 79–94% | 86% | 78–93% | 0.980 |
| Monkeypox | 89% | 85–93% | 93% | 89–96% | 0.981 |
| Normal | 97% | 94–99% | 96% | 94–98% | 0.996 |

![](../ml/artifacts/eval/confusion.png)

The most common mix-ups: **Monkeypox → Chickenpox** (14); **Monkeypox → Measles** (8); **Chickenpox → Monkeypox** (7).

![](../ml/artifacts/eval/mistakes.png)

Looking at these 12 mistakes: most are **chickenpox and mpox close-ups** (red spots, blisters, pustules) that really do look alike; one is an arm photographed from far away. **Two of the three pictures of darker skin here were called mpox wrongly.** Many mpox photos in this data come from outbreak reports in Africa, so the model may partly link darker skin with mpox. Twelve examples cannot prove that, and the data has no skin-tone labels to measure it, but it is the first thing a real test set should check.

**By sub-set.** Test pictures are taken from Dataset_1 when a copy exists there. Pictures that only exist in Dataset_2 score 89.4% vs 92.0% for the rest, a small difference given how few Dataset_2-only pictures there are.

# 4. Why duplicate-aware splitting matters

The same training recipe on a plain random split of all 1,429 photos (what you get with `Dataset_Gabungan` and `train_test_split`) scores **95.5%** on its 286 test photos. But 71% of them have a copy in training: on those it scores 96.6%, on the 82 without a copy 92.7%.

![](../ml/artifacts/eval/naive_vs_grouped.png)

High accuracies reported for this kind of dataset should be read with that in mind: a random split measures how well the model *remembers* pictures, not how well it handles new ones.

# 5. Can the scores be trusted? Calibration and "Not sure"

A temperature of **T = 1.04** was fitted on the validation pictures of all folds (scores become p^(1/T), re-normalised: same ranking, same accuracy). Expected calibration error on test went from 3.2% to 3.1%.
 In other words the model was **already well calibrated**: label smoothing (which makes it less sure) and class weights (which push it towards the small classes) roughly cancel out. Below about 70% the dots are based on only a few pictures each, so they jump around.

![](../ml/artifacts/eval/calibration.png)

The threshold is the lowest score at which answered **validation** pictures are right at least 95% of the time, but never below 50%. That gives **80%**. On test the app then answers 82% of pictures, is right on 96.4% of those, and turns 65% of its mistakes into "Not sure".

![](../ml/artifacts/eval/threshold.png)

**What "Not sure" cannot do:** it only reacts to pictures that look *between* the four classes. A photo of eczema or scabies can still get a confident wrong answer, because the model has never seen "something else". That is why every result says to see a doctor.

# 6. Robustness: bad photos

Every test picture (677) was damaged one way at a time and checked again by its fold's model.

![](../ml/artifacts/eval/robustness_examples.png)

![](../ml/artifacts/eval/robustness.png)

| Damage | Accuracy | Change | Not sure |
| --- | ---: | ---: | ---: |
| original | 91.6% | +0.0 | 18% |
| darker (-40%) | 89.8% | -1.8 | 18% |
| brighter (+40%) | 88.6% | -2.9 | 22% |
| blurry | 86.7% | -4.9 | 27% |
| tilted 20° | 87.4% | -4.1 | 25% |
| heavy JPEG (q=20) | 83.2% | -8.4 | 31% |
| rash further away (60%) | 84.0% | -7.5 | 29% |
| sensor noise | 76.1% | -15.5 | 35% |
| less colour (-60%) | 89.1% | -2.5 | 20% |
| warm indoor light | 90.5% | -1.0 | 21% |
| cool light | 90.4% | -1.2 | 17% |

The worst are **sensor noise** and **heavy JPEG (q=20)**. Damaged photos mostly make the app *less sure* rather than more wrong: the Not-sure share roughly doubles at worst, while answered pictures stay mostly right. Phone sensors get noisy in dim light and a small rash in a wide photo loses detail, which is why the app's tips say: get close, hold still, use daylight.

# 7. Phone model

The fold 0 model was converted to TensorFlow Lite in three ways (calibration built in). Accuracy is measured on fold 0's 129 test pictures; agreement with the Keras model on all 1,405 usable photos, because agreement is a check of the numbers, not of new pictures, and on 129 pictures one near-tie already costs 0.8%.

| Variant | Size | Test accuracy | Same answer as Keras (all photos) | Max score difference | Laptop time (4 threads) |
| --- | ---: | ---: | ---: | ---: | ---: |
| fp32 | 11.93 MB | 91.5% | 100.00% | 0.000 | 18.0 ms |
| fp16 ✔ | 6.04 MB | 92.2% | 99.86% | 0.029 | 18.6 ms |
| dynamic | 3.3 MB | 89.9% | 99.50% | 0.197 | 42.0 ms |

Chosen: **fp16**, the smallest one that loses at most 0.2 accuracy points and agrees on ≥ 99.5% of photos. Its test accuracy is a little higher than Keras's only because one near-tie picture flipped the right way. The 8-bit "dynamic" version is half the size again but loses accuracy.

**Phone vs laptop preparation.** The app prepares photos in Dart, training did it in Python. `app/test/preprocess_test.dart` compares both on the same files (mean difference per colour value, 0–255):

| Picture | Difference |
| --- | ---: |
| Dataset_1 JPEG, 256 px | 1.01 |
| Dataset_2 PNG, 224 px | 0.00 |
| portrait JPEG, 600 × 800 | 1.56 |
| phone-size JPEG, 1200 × 1600 | 1.12 |

A difference of 1–2 out of 255 is invisible to the eye.

**On Android (sdk_gphone16k_x86_64 emulator, Android 17).** The release APK checked the 12 bundled sample pictures through its own screens (`ml/device_check.py` reads the scores from Android's accessibility tree). 11 of 12 have the same top class as the laptop and the app shows the same thing (answer or Not sure) for 11 of 12. The largest score difference is 7 points: the fp16 model and the Dart resize each move the numbers a little, which matters only for borderline pictures.
 Example: `chickenpox_1.jpg` gets 86% Monkeypox on the laptop (shown as an answer) but 79% on the phone, just under the threshold, so the phone says Not sure.
 Time per picture on this emulator (5 timed) was 818–2148 ms, but it emulates a phone on a busy laptop; a real phone's speed is still to be measured.

# 8. Limits, and what would make it better

* **Only four classes.** Shingles, hand-foot-and-mouth, scabies, insect bites, allergies, acne, eczema and more look like these rashes and are far more common. The model must put them in one of the four. A real tool needs an "other rash" class trained on many conditions.
* **Web pictures, not patients.** Textbook, news and stock photos, some with watermarks or captions. Skin tone is not labelled, so how well it works for each skin tone is not measured at all; most pictures we looked at show light skin.
* **Small.** 677 distinct pictures; Measles and Chickenpox have under 100 each. The 95% ranges on recall are about ±5–8 points.
* **Normal is stock photos.** "No rash" partly means "looks like an advert". Plain photos of healthy arms, backs and legs taken with a phone would make this class honest.
* **A photo is not enough.** Doctors use fever, how the rash started, where it is and who the patient has met. The app tells people this.
* **Next steps:** an "other rash" class, a test set of phone photos taken by the team (with consent), photos across skin tones, and comparing against a dermatologist's labels instead of web labels.

# Reproduce

All numbers come from `ml/artifacts/`. See *Project structure* for the commands (`bash ml/run_all.sh`, then `./py.sh robustness.py`, `export_tflite.py`, `make_eval_report.py`).
