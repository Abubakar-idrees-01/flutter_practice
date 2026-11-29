# SkinSight — progress checklist

Take a photo of a skin rash and SkinSight says which of four looks it is
closest to: **Chickenpox, Measles, Monkeypox (mpox) or Normal skin**, offline.
It is a study project and **not a medical diagnosis**. This file is the source
of truth for "where are we?". Items are ticked as they land on `main`.

## Phase 0 — Setup
- [x] Dataset kept out of git (`.gitignore`); Python with TensorFlow 2.21 (`ml/py.sh`)
- [x] README and this checklist

## Phase 1 — Clean the data
- [x] Find duplicate photos: fingerprint (MobileNetV3) + crop-tolerant pixel check → 1,429 photos are 681 groups
- [x] Drop photos that appear under two different labels (18, plus one 6-photo mixed group)
- [x] Split by duplicate group: 5 folds, 0% of test pictures have a copy in training (naive split: 71%)
- [x] Data report with charts (`ml/data_report.py` → `ml/artifacts/charts/`)

## Phase 2 — Train
- [x] MobileNetV3-Large, head (8 epochs) + fine-tune (up to 15), 5 folds + naive run, ~20 min each on CPU
- [x] Rule fixed: the model always comes from the fine-tune stage (fold 1 had kept a head-only epoch; both numbers in the report)

## Phase 3 — Evals
- [x] **91.6%** accuracy on 677 test pictures (folds 87.6–93.4%), macro-F1 89.3%, bootstrap 95% ranges
- [x] Calibration (T = 1.04, already calibrated) and "Not sure" below 80% (answers 82%, right on 96.4%)
- [x] Robustness: worst are sensor noise (−15.5) and heavy JPEG (−8.4); Not-sure rate rises instead
- [x] Leakage check: naive photo split 95.5% (71% of its test photos have a copy in training)
- [x] Eval report written from the numbers (`ml/make_eval_report.py`)

## Phase 4 — Phone model
- [x] TFLite fp32 / fp16 / int8 compared; **fp16, 6 MB**, same answer as Keras on 99.86% of 1,405 photos
- [x] On Android (emulator): 11/12 samples show the same as the laptop (one borderline case 86% → 79%)

## Phase 5 — Flutter app
- [x] Photo from camera / gallery / samples, result with all 4 scores, "Not sure"
- [x] Welcome disclaimer, "see a doctor" + urgent signs on every result, history with "what the doctor said", Learn tab (Urdu names)
- [x] 25 tests (Dart = Python preprocessing within 1.6/255), app icon
- [x] Release APKs (`--split-per-abi`, arm64 17.8 MB), checked on the Android emulator
- [ ] Try it on a real phone with the camera (needs the user's device)

## Phase 6 — Docs
- [x] How it works, Project structure, Eval report, User guide, Licences (Markdown + PDF), screenshots, diagrams

## Next ideas
- [ ] An "other rash" class (eczema, scabies, allergy, acne, shingles…) so the app can say "none of these"
- [ ] A test set of real phone photos (with consent), across skin tones
- [ ] Check the possible "darker skin → mpox" bias seen in the mistakes
- [ ] Replace the bundled sample pictures with pictures we have rights to before publishing
