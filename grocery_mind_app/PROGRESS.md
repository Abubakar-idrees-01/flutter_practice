# GroceryMind — progress checklist

Point the phone at a fruit, vegetable or pantry item and GroceryMind names it,
offline. This file is the source of truth for "where are we?" — items are
ticked as they land on `main`.

## Phase 0 — Setup
- [x] Dataset kept out of git (`.gitignore`), Python venv (`.venv/`, TensorFlow CPU)
- [x] Licence check of the source datasets (see `docs/`)
- [x] README and this checklist

## Phase 1 — Clean the data
- [x] 104 classes → 65 general classes (`ml/class_map.csv`)
- [x] Grey letterbox bars cut off, centre-square crop, 224 px (`ml/prepare_data.py`)
- [x] Data report with charts (`ml/data_report.py` → `ml/artifacts/charts/data_*.png`)

## Phase 2 — Train
- [ ] Baseline (frozen backbone + new head)
- [ ] Fine-tuned model

## Phase 3 — Evals
- [ ] Accuracy, top-3, macro-F1, per-class, confusion pairs
- [ ] Harder "new shop visit" test (official Klasson split)
- [ ] "Not sure" threshold, speed and size

## Phase 4 — Phone model
- [ ] TFLite export + check it matches the Keras model

## Phase 5 — Flutter app
- [ ] Scan from camera / gallery, top-3 results, "not sure" state
- [ ] Item info cards, history, shopping list
- [ ] Tests, APK
- [ ] Try it on a real phone (needs the user's device)

## Phase 6 — Samples and docs
- [ ] `samples/` photos the model never trained on
- [ ] PDFs: How it works, Project structure, Eval report, User guide
