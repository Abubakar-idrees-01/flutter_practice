---
title: SkinSight project structure
subtitle: Every folder and file, and how to rebuild everything from the raw photos
date: November 2026
---

# The big picture

![](img/training.svg)

SkinSight has two halves:

* **`ml/`** (Python) turns the raw photos into a trained, tested model file.
* **`app/`** (Flutter) is the phone app that runs that model file.

The only things that pass from `ml/` to `app/` are four files in
`app/assets/model/`: the model (`skinsight.tflite`), `labels.txt`,
`condition_info.json` and `model_meta.json`.

# Folders

```
Infectious Skin Disease/
├── README.md                      start here
├── PROGRESS.md                    checklist: what is done, what is next
├── Infectious Skin Disease Dataset/   raw photos, NOT in git (133 MB)
│   ├── Dataset_1/  Dataset_2/  Dataset_Gabungan/
├── ml/                            Python: data → model → evals
│   ├── py.sh                      runs a script with the TensorFlow Python
│   ├── run_all.sh                 trains + evaluates all 6 runs
│   ├── prepare_data.py            step 1  photos → 224 px array
│   ├── find_duplicates.py         step 2  copies → groups, label conflicts
│   ├── splits.py                  step 3  5 folds by group (+ naive split)
│   ├── data_report.py             step 3b charts about the data
│   ├── train.py                   step 4  MobileNetV3 transfer learning
│   ├── evaluate.py                step 5  per-run predictions + summary
│   ├── robustness.py              step 5b damaged photos
│   ├── export_tflite.py           step 6  Keras → TFLite, checks, → app
│   ├── make_samples.py            step 7  test pictures for trying the app
│   ├── make_eval_report.py        step 8  writes docs/EVAL_REPORT.md
│   ├── make_test_fixtures.py      pictures for the app's parity test
│   ├── chart_style.py             one look for every chart
│   ├── content/condition_info.json   the text the app shows per class
│   ├── artifacts/                 results that ARE in git
│   │   ├── labels.txt, duplicates.json, data_summary.json
│   │   ├── charts/                data charts
│   │   └── eval/                  metrics.json, per_class.csv, charts…
│   └── work/                      big temporary files, NOT in git
│       ├── images_224.npy, meta.csv, pairs.csv, fingerprints.npy
│       └── runs/fold0 … fold4, naive/   models + predictions
├── app/                           Flutter app (Android)
│   ├── lib/                       Dart code (see below)
│   ├── assets/model/              model + labels + texts + meta
│   ├── assets/samples/            12 test pictures + samples.json
│   └── test/                      25 tests + fixtures
├── samples/                       20 test pictures + what the model says
└── docs/                          these guides (Markdown → PDF)
```

# The ML scripts, in order

| Step | Script | Reads | Writes |
| --- | --- | --- | --- |
| 1 | `prepare_data.py` | raw photos | `work/images_224.npy`, `work/meta.csv`, `artifacts/labels.txt` |
| 2 | `find_duplicates.py` | the array | `work/pairs.csv`, groups in `meta.csv`, `artifacts/duplicates.json` |
| 3 | `splits.py` | `meta.csv` | `fold` column in `meta.csv` |
| 3b | `data_report.py` | all of the above | `artifacts/charts/data_*.png`, `data_summary.json` |
| 4 | `train.py --split foldK` | array + split | `work/runs/foldK/best.keras`, `history.csv`, `train_info.json` |
| 5 | `evaluate.py --split foldK` | model | `work/runs/foldK/{val,test}_{idx,probs}.npy` |
| 5 | `evaluate.py --summary` | all runs | `artifacts/eval/metrics.json`, `per_class.csv`, charts |
| 5b | `robustness.py` | all fold models | `artifacts/eval/robustness.*` |
| 6 | `export_tflite.py` | fold 0 model | `artifacts/eval/tflite.json`, `app/assets/model/*` |
| 7 | `make_samples.py` | fold 0 predictions | `samples/`, `app/assets/samples/` |
| 8 | `make_eval_report.py` | every result file | `docs/EVAL_REPORT.md` |

Only `splits.py` decides who is in train, validation and test, and every
other script asks it (`splits.get(meta, "fold0")`), so the splits can never
drift apart between training and evaluation.

# The app code

| File | What it does |
| --- | --- |
| `lib/main.dart` | Starts the app, shows the welcome screen until the disclaimer is accepted, then three tabs |
| `lib/app_scope.dart` | Hands the store and the classifier to every screen |
| `lib/theme.dart` | Colours, fonts, one colour per class (same as the charts) |
| `lib/services/preprocess.dart` | Photo → 224 × 224 numbers, same steps as `prepare_data.py` |
| `lib/services/classifier.dart` | Loads the TFLite model, runs it in a background isolate |
| `lib/models/scan_result.dart` | The 4 scores, best first, and the confident / not-sure verdict |
| `lib/models/condition_info.dart` | Reads the per-class texts |
| `lib/state/app_store.dart` | History and "disclaimer accepted", saved on the phone |
| `lib/screens/welcome_screen.dart` | First launch: what SkinSight is and is not |
| `lib/screens/check_screen.dart` | Take / choose a photo, or a sample picture |
| `lib/screens/result_screen.dart` | Verdict, all 4 scores, info, urgent signs, "what did the doctor say?" |
| `lib/screens/history_screen.dart` | Past checks with thumbnails |
| `lib/screens/learn_screen.dart` | Facts about each disease |
| `lib/screens/about_screen.dart` | How it works, test numbers, limits, privacy |
| `lib/widgets/common.dart` | Score bars, bullet lists, the red urgent box, the not-a-diagnosis box |

# Rebuild everything

From `Infectious Skin Disease/ml/` (about 2½ hours on a laptop CPU):

```bash
./py.sh prepare_data.py          # 1 min
./py.sh find_duplicates.py       # ~15 min (fingerprints + pixel check, cached after)
./py.sh splits.py
./py.sh data_report.py
bash run_all.sh                  # 6 × ~20 min: train + evaluate, then the summary
./py.sh robustness.py            # ~5 min
./py.sh export_tflite.py         # → app/assets/model/
./py.sh make_samples.py          # → samples/, app/assets/samples/
./py.sh make_eval_report.py      # → docs/EVAL_REPORT.md
./py.sh make_test_fixtures.py    # → app/test/fixtures/
```

Then the app, from `Infectious Skin Disease/app/`:

```bash
flutter test                     # 25 tests
flutter build apk --release --split-per-abi
```

And the PDFs: `python3 docs/make_diagrams.py && bash docs/build_pdfs.sh`.

`py.sh` uses the Python at `SS_PYTHON` if set, otherwise the laptop's
existing TensorFlow environment. Versions: `ml/requirements.txt`.
