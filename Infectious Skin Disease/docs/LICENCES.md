---
title: Licences and data rights
subtitle: What the SkinSight training pictures allow, and what they do not
date: November 2026
---

# The pictures

SkinSight was trained on the **Infectious Skin Disease Dataset**, a collection
of web images in four folders (Chickenpox, Measles, Monkeypox, Normal), split
into `Dataset_1` (256 px JPG), `Dataset_2` (224 px PNG) and `Dataset_Gabungan`
(the two merged; *gabungan* is Indonesian for "combined").

* The pictures were **collected from the internet** (news sites, health pages,
  stock-photo sites). Several still show watermarks or caption text. The
  copyright of each picture stays with whoever took it.
* No licence file came with the folders we used. **Before publishing the app
  or the pictures anywhere, check the licence on the page you downloaded the
  dataset from**, and credit its authors.
* Many "Normal" pictures are stock photos (models touching their faces). Stock
  photos are licensed for specific uses only.

**What this means for SkinSight**

| Use | OK? |
| --- | --- |
| Study, coursework, a portfolio on a private repo | Yes |
| Showing results and charts in a report | Yes, with a credit to the dataset |
| Putting the raw pictures in a public repo | No: they are kept out of git (`.gitignore`) |
| Bundling the 12 sample pictures in an app on the Play Store | No: replace them with pictures you have rights to |
| Selling the app or the model | Not without (1) pictures you have rights to and (2) medical-device advice |

# Medical rules

An app that suggests what disease someone has can count as a **medical
device** (e.g. EU MDR, US FDA "Software as a Medical Device"). Google Play
also has rules for health apps. SkinSight is a student project and says so on
first launch and on every result. Publishing it as a health tool would need
clinical data, a proper evaluation and regulatory advice.

# Software

| Part | Licence |
| --- | --- |
| Flutter, Dart packages (`tflite_flutter`, `image`, `image_picker`, `shared_preferences`) | BSD-3 / Apache-2.0 / MIT |
| TensorFlow, Keras | Apache-2.0 |
| MobileNetV3 ImageNet weights (Keras Applications) | Apache-2.0 |
| scikit-learn, NumPy, pandas, Pillow, matplotlib | BSD / HPND / PSF-style |
