# SkinSight

Take a photo of a skin rash and SkinSight tells you which of four looks it is
closest to: **Chickenpox, Measles, Monkeypox (mpox) or Normal skin**.
It works **offline, on the phone**: a small image model (MobileNetV3,
TensorFlow Lite) runs inside a Flutter app.

> **Not a medical device.** SkinSight is a student project. It can be wrong,
> and it only knows four classes, so any other skin problem will still be put
> into one of them. Always see a doctor about a rash.

> Status and next steps: [PROGRESS.md](PROGRESS.md)

## Folders

| Folder | What is inside |
| --- | --- |
| `ml/` | Python: duplicate check, data cleaning, training, evals, TFLite export |
| `ml/artifacts/` | The trained model, labels, eval numbers and charts |
| `app/` | The Flutter app |
| `docs/` | Guides (Markdown + PDF) |
| `Infectious Skin Disease Dataset/` | The raw photos, **not in git** (133 MB) |

## Data

The *Infectious Skin Disease Dataset*: web photos in two sub-sets
(`Dataset_1`, 659 photos at 256 px; `Dataset_2`, 770 photos at 224 px), plus
`Dataset_Gabungan` ("combined" in Indonesian), which is just the two merged.
Many photos appear in both sub-sets, so the scripts group duplicates before
splitting (see `ml/find_duplicates.py`).
