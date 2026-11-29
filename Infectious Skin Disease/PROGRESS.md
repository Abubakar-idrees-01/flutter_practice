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
- [ ] MobileNetV3, frozen head + fine-tune, CPU

## Phase 3 — Evals
- [ ] Test accuracy, per-class recall/precision, confusion matrix
- [ ] Calibration and a "Not sure" threshold
- [ ] Robustness (light, blur, tilt, JPEG)
- [ ] Leakage check: score with and without duplicate-aware splitting
- [ ] Eval report written from the numbers

## Phase 4 — Phone model
- [ ] TFLite export, same answers as Keras

## Phase 5 — Flutter app
- [x] Photo from camera / gallery / samples, result with all 4 scores, "Not sure"
- [x] Welcome disclaimer, "see a doctor" + urgent signs on every result, history with "what the doctor said", Learn tab (Urdu names)
- [x] 25 tests (Dart = Python preprocessing within 1.6/255), app icon
- [ ] Release APK, check on Android

## Phase 6 — Docs
- [x] Project structure, Licences, User guide, diagrams
- [ ] How it works, Eval report (need the final numbers), screenshots, PDFs
