# GroceryMind

Point your phone at a fruit, a vegetable or a pantry item and GroceryMind tells
you what it is — **offline, on the phone**. A small image-recognition model
(MobileNet, TensorFlow Lite) runs inside a Flutter app.

> Status: work in progress — see [PROGRESS.md](PROGRESS.md).

## Folders

| Folder | What is inside |
| --- | --- |
| `ml/` | Python: data cleaning, training, evals, TFLite export |
| `ml/artifacts/` | The trained model, labels, eval numbers and charts |
| `app/` | The Flutter app |
| `samples/` | Test photos the model never saw while training |
| `docs/` | Guides and reports (Markdown + PDF) |
| `GroceryMerged/` | The raw dataset — **not in git** (881 MB) |

## Data and licences

Built from two public research datasets, merged into 65 classes:

- **Grocery Store Dataset** — M. Klasson, C. Zhang, H. Kjellström, WACV 2019.
  MIT licence (Copyright (c) 2019 Marcus Klasson).
- **Freiburg Groceries Dataset** — P. Jund, N. Abdo, A. Eitel, W. Burgard, 2016.
  No licence is published, so all rights stay with the authors. Fine for
  study; **before selling the app, replace these 23 pantry classes with our
  own photos or get the authors' permission.**

See [docs/LICENCES.md](docs/LICENCES.md) for details.
