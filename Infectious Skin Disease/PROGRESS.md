# SkinSight — progress checklist

Take a photo of a skin rash and SkinSight says which of four looks it is
closest to: **Chickenpox, Measles, Monkeypox (mpox) or Normal skin**, offline.
It is a study project and **not a medical diagnosis**. This file is the source
of truth for "where are we?". Items are ticked as they land on `main`.

## Phase 0 — Setup
- [x] Dataset kept out of git (`.gitignore`); Python with TensorFlow 2.21 (`ml/py.sh`)
- [x] README and this checklist

## Phase 1 — Clean the data
- [ ] Find duplicate photos (Dataset_1 and Dataset_2 share many photos)
- [ ] Drop photos that appear under two different labels
- [ ] Split by duplicate group so no photo leaks from train into test
- [ ] Data report with charts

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
- [ ] Photo from camera / gallery / samples, result with all 4 scores, "Not sure"
- [ ] Clear medical disclaimer, "see a doctor" guidance, history
- [ ] Tests, release APK

## Phase 6 — Docs
- [ ] How it works, Project structure, Eval report, User guide (Markdown + PDF)
