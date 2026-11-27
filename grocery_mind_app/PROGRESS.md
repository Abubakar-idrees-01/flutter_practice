# GroceryMind — progress checklist

Point the phone at a fruit, vegetable or pantry item and GroceryMind names it,
offline. This file is the source of truth for "where are we?" — items are
ticked as they land on `main`.

## Phase 0 — Setup
- [x] Dataset kept out of git (`.gitignore`); Python with TensorFlow 2.21 (`ml/py.sh`)
- [x] Licence check of the source datasets ([docs/LICENCES.md](docs/LICENCES.md))
- [x] README and this checklist

## Phase 1 — Clean the data
- [x] 104 classes → 65 general classes (`ml/class_map.csv`)
- [x] Grey letterbox bars cut off, centre-square crop, 224 px (`ml/prepare_data.py`)
- [x] Data report with charts (`ml/data_report.py` → `ml/artifacts/charts/`)
- [x] Info card per class: Urdu name, tip, nutrition (`ml/content/`)

## Phase 2 — Train
- [x] MobileNetV3-Large, stage A head (5 epochs) + stage B fine-tune (10), 98 min on CPU
- [x] Validation 95.3%, top-3 98.5%

## Phase 3 — Evals
- [x] Test: **95.6%** accuracy, **98.6%** top-3, 96.2% macro-F1 (989 photos)
- [x] Per class, mix-ups, category confusion, example mistakes
- [x] Calibration (temperature 0.65, ECE 8.8% → 1.2%) and "Not sure" threshold 68%
- [x] Robustness: darker/brighter/blur/tilt/JPEG/smaller item/noise/colour
- [x] Harder "new shop visit" test (official Klasson split): **89.4%** on fruit/veg/dairy & drinks (vs 99.1% random split)
- [x] Eval report written from the numbers (`ml/make_eval_report.py`)

## Phase 4 — Phone model
- [x] TFLite fp32 / fp16 / int8 compared; **fp16, 6.2 MB**, same answers as Keras on 100% of test photos
- [x] Dart preprocessing = Python preprocessing (parity tests on 4 photos)
- [x] On Android (emulator): 15/15 sample photos give the same first answer as the laptop

## Phase 5 — Flutter app
- [x] Scan from camera / gallery / bundled samples, top-3, "Not sure" state
- [x] Info cards (local name, storage tip, nutrition), history with corrections, shopping list, About
- [x] App name + icon, release APKs build (`--split-per-abi`)
- [x] 22 tests; screenshots tool
- [ ] Try it on a real phone (needs the user's device)

## Phase 6 — Samples and docs
- [x] `samples/`: 40 random test photos + what the model says (40/40 right)
- [x] PDFs: How it works, Project structure, Eval report, User guide, Licences

## Next ideas
- [ ] Own photos from Pakistani shops/kitchens (30–50 per item) + local items (karela, bhindi, tinda…)
- [ ] Replace the Freiburg pantry photos before selling (licence)
- [ ] Training augmentation for the weak spots: smaller items, noise, blur
- [ ] Live camera mode (scan without pressing the shutter)
