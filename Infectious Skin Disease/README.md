# SkinSight

<img src="docs/img/icon.png" width="96" align="right" alt="SkinSight icon">

Take a photo of a skin rash and SkinSight tells you which of four looks it is
closest to: **Chickenpox, Measles, Monkeypox (mpox) or Normal skin**.
It works **offline, on the phone**: a small image model (MobileNetV3,
TensorFlow Lite) runs inside a Flutter app.

> **Not a medical device.** SkinSight is a student project. It can be wrong,
> and it only knows four classes, so any other skin problem will still be put
> into one of them. Always see a doctor about a rash.

> Status and next steps: [PROGRESS.md](PROGRESS.md)

## Results in one look

* **91.6% accuracy** on 677 test pictures (5-fold cross-validation, 95% range 89.5–93.7%).
  Recall: chickenpox 87%, measles 87%, mpox 89%, healthy skin 97%.
* Below **80%** the app says **"Not sure"**: it then answers 82% of pictures and is right on 96% of those.
* The dataset's two halves are mostly **the same pictures twice**. Every test here keeps copies
  apart; a plain random split would score 95.5% because 71% of its test photos are also in training.
* Phone model: **6 MB** (TFLite fp16); on Android it shows the same answer as the laptop on 11 of 12 samples.

## Read these first

| Guide | For |
| --- | --- |
| [User guide](docs/USER_GUIDE.md) ([PDF](docs/pdf/USER_GUIDE.pdf)) | Installing and using the app |
| [How it works](docs/HOW_IT_WORKS.md) ([PDF](docs/pdf/HOW_IT_WORKS.pdf)) | From photo to answer, and how the model learned |
| [Eval report](docs/EVAL_REPORT.md) ([PDF](docs/pdf/EVAL_REPORT.pdf)) | How good it is, where it fails, duplicates, robustness, phone vs laptop |
| [Project structure](docs/PROJECT_STRUCTURE.md) ([PDF](docs/pdf/PROJECT_STRUCTURE.pdf)) | Every file, and how to rebuild everything |
| [Licences](docs/LICENCES.md) ([PDF](docs/pdf/LICENCES.pdf)) | What the pictures allow, medical-device rules |
| [samples/](samples/README.md) | 20 test pictures + what the model says for each |

## Folders

| Folder | What is inside |
| --- | --- |
| `ml/` | Python: duplicate check, data cleaning, training, evals, TFLite export |
| `ml/artifacts/` | The trained model, labels, eval numbers and charts |
| `app/` | The Flutter app |
| `samples/` | Test pictures the model never saw while learning |
| `docs/` | Guides (Markdown + PDF) |
| `Infectious Skin Disease Dataset/` | The raw photos, **not in git** (133 MB) |

## Data

The *Infectious Skin Disease Dataset*: web photos in two sub-sets
(`Dataset_1`, 659 photos at 256 px; `Dataset_2`, 770 photos at 224 px), plus
`Dataset_Gabungan` ("combined" in Indonesian), which is just the two merged.
Many photos appear in both sub-sets, so the scripts group duplicates before
splitting (see `ml/find_duplicates.py`). The photos are web images with no
licence file: they stay out of git and are for study only (see Licences).
