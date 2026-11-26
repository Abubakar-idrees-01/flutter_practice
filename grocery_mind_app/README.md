# GroceryMind

<img src="docs/img/icon.png" width="96" align="right" alt="GroceryMind icon">

Point your phone at a fruit, a vegetable or a pantry item and GroceryMind tells
you what it is — **offline, on the phone**. A small image-recognition model
(MobileNetV3, TensorFlow Lite) trained on ~7,000 shop photos of 65 kinds of
groceries runs inside a Flutter app. It shows the local name (e.g. *Seb*),
a storage tip and nutrition, says **"Not sure"** instead of guessing wildly,
and keeps a history and a shopping list.

> Status and next steps: [PROGRESS.md](PROGRESS.md)

## Read these first

| Guide | For |
| --- | --- |
| [User guide](docs/USER_GUIDE.md) ([PDF](docs/pdf/USER_GUIDE.pdf)) | Installing and using the app, testing with sample photos |
| [How it works](docs/HOW_IT_WORKS.md) ([PDF](docs/pdf/HOW_IT_WORKS.pdf)) | From photo to answer, how the model was trained |
| [Eval report](docs/EVAL_REPORT.md) ([PDF](docs/pdf/EVAL_REPORT.pdf)) | How good it is, where it fails, phone vs laptop checks |
| [Project structure](docs/PROJECT_STRUCTURE.md) ([PDF](docs/pdf/PROJECT_STRUCTURE.pdf)) | Every file, and how to rebuild everything |
| [Licences](docs/LICENCES.md) | What the training data allows |
| [samples/](samples/README.md) | 40 test photos + what the model says for each |

## Folders

| Folder | What is inside |
| --- | --- |
| `ml/` | Python: data cleaning, training, evals, TFLite export |
| `ml/artifacts/` | The trained model, labels, eval numbers and charts |
| `app/` | The Flutter app (`flutter test`, `flutter build apk --split-per-abi`) |
| `samples/` | Test photos the model never saw while training |
| `docs/` | Guides (Markdown + PDF) |
| `GroceryMerged/` | The raw dataset — **not in git** (881 MB) |

## Data and licences

Built from two public research datasets, merged into 65 classes:

- **Grocery Store Dataset** — M. Klasson, C. Zhang, H. Kjellström, WACV 2019.
  MIT licence (Copyright (c) 2019 Marcus Klasson).
- **Freiburg Groceries Dataset** — P. Jund, N. Abdo, A. Eitel, W. Burgard, 2016.
  No licence is published, so all rights stay with the authors. Fine for
  study; **before selling the app, replace these 23 pantry classes with our
  own photos or get the authors' permission.**
