---
title: GroceryMind — project structure
subtitle: Every folder and file, and how to rebuild everything from scratch
date: November 2026
---

# Folder map

```
grocery_mind_app/
├── README.md               short intro + links
├── PROGRESS.md             checklist of the phases (source of truth for "where are we?")
├── .gitignore              keeps the dataset, venv and big work files out of git
├── GroceryMerged/          raw dataset, 881 MB — NOT in git (download separately)
├── ml/                     Python: everything about the model
│   ├── py.sh               runs a script with the Python that has TensorFlow
│   ├── requirements.txt    Python packages and versions
│   ├── class_map.csv       104 original classes → 65 GroceryMind classes
│   ├── prepare_data.py     1  clean photos → work/images_224.npy + work/meta.csv
│   ├── data_report.py      1b charts about the data
│   ├── train.py            2  train the model (stage A + stage B)
│   ├── evaluate.py         3  test numbers + charts
│   ├── export_tflite.py    4  make the phone model, check it, copy into the app
│   ├── make_samples.py     6  sample photos for hand testing
│   ├── make_eval_report.py 6  writes docs/EVAL_REPORT.md from the numbers
│   ├── make_test_fixtures.py   photos for the app's "same preprocessing" test
│   ├── chart_style.py      shared colours and fonts for every chart
│   ├── content/
│   │   ├── make_class_info.py  writes the info cards (Urdu name, tip, nutrition)
│   │   └── class_info.json
│   ├── artifacts/          small results that ARE in git
│   │   ├── labels.txt          the 65 class names, in model output order
│   │   ├── grocerymind.tflite  the phone model (not in git; the app copy is)
│   │   ├── data_summary.json
│   │   ├── charts/             data charts
│   │   └── eval/main/, eval/official/   metrics.json, per_class.csv, charts
│   └── work/               big, re-creatable files — NOT in git
│       ├── images_224.npy      all 9,890 photos, cleaned (1.5 GB)
│       ├── meta.csv
│       └── runs/<name>/        best.keras, history.csv, train_info.json
├── app/                    the Flutter app
│   ├── pubspec.yaml        packages: tflite_flutter, image, image_picker, shared_preferences
│   ├── assets/model/       grocerymind.tflite, labels.txt, class_info.json, model_meta.json
│   ├── assets/samples/     15 sample photos for "Try a sample photo"
│   ├── lib/                the app code (see below)
│   └── test/               21+ tests
├── samples/                40 test photos + README table (what the model says for each)
└── docs/                   these guides (Markdown) + pdf/ + build_pdfs.sh
```

# The app code (`app/lib/`)

| File | Job |
| --- | --- |
| `main.dart` | Starts the app, loads saved data, starts loading the model, bottom tabs |
| `app_scope.dart` | Hands the store and the classifier to every screen |
| `theme.dart` | Colours, fonts, button shapes |
| `models/class_info.dart` | Info card data (name, Urdu name, category, tip, nutrition) + category colours/icons |
| `models/scan_result.dart` | Top-3 guesses and the "sure / not sure" rule |
| `services/preprocess.dart` | Photo → 224 × 224 numbers, same as `ml/prepare_data.py` |
| `services/classifier.dart` | Loads the TFLite model; runs preprocessing + model in a background isolate |
| `state/app_store.dart` | History (last 60 scans, corrections) and shopping list, saved on the phone |
| `screens/scan_screen.dart` | Home: take photo / gallery / sample photos, tips |
| `screens/result_screen.dart` | The answer, "Not sure" choices, top-3, info card, add to list, correct |
| `screens/history_screen.dart` | Past scans |
| `screens/list_screen.dart` | Shopping list |
| `screens/item_screen.dart` | Info page for one item |
| `screens/about_screen.dart` | How it works, test numbers, all 65 items, credits |
| `widgets/common.dart` | Shared pieces: category chip, confidence bar, info card, item picker |

**Tests (`app/test/`)**: the scan result rules, saving/loading history and
the list (including broken saved data), every label has an info card,
preprocessing (including *Dart output = Python output* on 4 real photos), and
widget tests of the main screens using a fake classifier.

# Rebuild everything, step by step

All commands start in `grocery_mind_app/`.

## 0. One-time setup

1. Put the dataset folder at `grocery_mind_app/GroceryMerged/`.
2. A Python 3.12 environment with the packages in `ml/requirements.txt`.
   On this laptop the existing `Summer_Grow/ai-env` is used by `ml/py.sh`;
   elsewhere: `python3 -m venv .venv && .venv/bin/pip install -r ml/requirements.txt`
   and run scripts with `GM_PYTHON=.venv/bin/python ml/py.sh <script>`.
3. Flutter 3.47+ and the Android SDK for the app.

## 1. Data

```bash
ml/py.sh prepare_data.py      # ~1 min  → ml/work/images_224.npy, meta.csv, artifacts/labels.txt
ml/py.sh data_report.py       # charts  → ml/artifacts/charts/
```

## 2. Train (laptop CPU, no GPU)

```bash
ml/py.sh train.py --name main --split random     --head-epochs 5 --ft-epochs 10
ml/py.sh train.py --name official --split official --head-epochs 5 --ft-epochs 10
```

`main` is the app's model. `official` is only for the harder "new shop visit"
test. Each takes a few hours on this laptop. Progress: `ml/work/train_<name>.log`.

## 3. Evaluate

```bash
ml/py.sh evaluate.py --name main
ml/py.sh evaluate.py --name official
```

## 4. Phone model

```bash
ml/py.sh export_tflite.py --name main   # also copies model + labels + info into app/assets/model/
```

## 5. Samples, report, PDFs

```bash
ml/py.sh make_samples.py
ml/py.sh make_eval_report.py
bash docs/build_pdfs.sh
```

## 6. App

```bash
cd app
flutter pub get
flutter test                                   # all tests
flutter build apk --release --split-per-abi    # → build/app/outputs/flutter-apk/
```

Use `app-arm64-v8a-release.apk` for almost every phone from the last 6 years.

# Adding your own photos later

1. Put new photos in a folder per class (e.g. `my_photos/Karela/*.jpg`).
2. Add rows to `GroceryMerged/train.csv` / `val.csv` / `test.csv` (or write a
   small script that does it) and a line per new class to `ml/class_map.csv`.
3. Add the info card row in `ml/content/make_class_info.py`.
4. Run steps 1 → 6 again. The app picks up the new labels automatically.

The **History** screen already collects your corrections — those photos are
the best next training data.
