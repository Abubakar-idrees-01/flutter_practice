---
title: How GroceryMind works
subtitle: From a photo to "Apple — 94% sure", explained step by step
date: November 2026
---

# The idea in one paragraph

GroceryMind is a phone app that recognises groceries from a photo. Inside it is
a small **neural network** — a program that learned to recognise 65 kinds of
fruit, vegetables, dairy, drinks and pantry items by looking at about 7,000
labelled shop photos. The network is stored in the app as one file
(`grocerymind.tflite`) and runs **on the phone itself**: no internet, no
server, and the photo never leaves the phone.

![](img/pipeline.svg)

# Part 1 — What happens when you scan

## Step 1: You give it a photo

From the camera or the gallery (`image_picker` package). The app asks for a
photo at most 1600 px wide — bigger is not useful and only slows things down.

## Step 2: The photo is prepared

The network was trained on square 224 × 224 pictures, so every photo is turned
into exactly that — **with the same steps that were used in training**
(`app/lib/services/preprocess.dart` copies `ml/prepare_data.py`):

1. **Turn it upright** — phones store a "rotate me" note (EXIF) instead of
   rotating the pixels; we apply it.
2. **Cut grey bars** — some training photos had flat grey borders; any such
   border is removed so the model never learns "grey bar = pantry item".
3. **Keep the centre square** — that is why the app says "keep it in the middle".
4. **Resize to 224 × 224** — linear resize for small photos, area-averaging for
   big camera photos. We measured which method matches Python's best (see the
   Eval report, "Phone vs laptop").
5. **Turn into numbers** — 224 × 224 × 3 colour values (0–255) = 150,528 numbers.

## Step 3: The network looks at it

The network is **MobileNetV3-Large**, a design made by Google for phones. It
is a stack of layers; each layer looks for patterns in the output of the
layer before it:

| Layers | What they notice (roughly) |
| --- | --- |
| first | edges, colour blobs |
| middle | textures — peel, netting, cardboard, shiny plastic, leaves |
| last | whole parts — a banana's curve, a milk carton's shape, a can's top |

At the end, the photo has been squeezed into **960 numbers** that describe it.
A final layer (the only part we built from scratch) turns those 960 numbers
into **65 scores**, one per item. A *softmax* makes the scores positive and
add up to 100%, so they can be read as "how sure".

## Step 4: Decide what to show

The app sorts the 65 scores and keeps the **top 3**.

* If the best score is **at or above the threshold**, the app names the item.
* If it is **below**, the app says **"Not sure"** and shows the top 3 as
  buttons. A wrong confident answer is worse than an honest "not sure".

Two details make these numbers honest:

* **Calibration.** Straight out of training, the model's scores were too
  modest — when it said "80%" it was right more often than 80%. One number, the
  *temperature* (0.65), was fitted on the validation photos to fix this and is
  built into the phone model. Now "90% sure" means right about 90% of the time
  (calibration error fell from 8.8% to 1.2%).
* **The threshold is 68%.** It was chosen on the validation photos as the
  lowest confidence where answered photos are right at least 98% of the time.
  On the test photos the app then answers 94.5% of photos, is right on 98% of
  those, and turns more than half of its mistakes into "Not sure".
* The app never shows "100% sure" — it caps at 99%.

## Step 5: You can correct it

"Wrong? Pick the right item" saves your answer next to the model's guess in
History. Those corrected photos are exactly what a future version should
be trained on.

# Part 2 — How the model was made

## The data

Two public research datasets of shop photos, merged and cleaned:

* **Grocery Store Dataset** (Klasson et al., 2019, Sweden) — fruit, vegetables,
  milk, yoghurt and juice cartons, photographed with a phone in shops.
* **Freiburg Groceries Dataset** (Jund et al., 2016, Germany) — pantry items
  like coffee, rice, pasta, chips, candy, oil.

The original 104 classes included Swedish brands (e.g. "Arla Standard Milk"),
which are useless in Pakistan. We **merged them into 65 general classes**
(`ml/class_map.csv`): five apple varieties → *Apple*, ten juice cartons →
*Juice*, and so on. Photos: **9,890**, split **70% train / 20% validation /
10% test**. The test photos are only used once, at the very end.

![](../ml/artifacts/charts/data_examples.png)

## Transfer learning

Training a network from zero needs millions of photos. We have 7,000. The
trick is **transfer learning**: start from a MobileNetV3 that Google already
trained on 1.2 million ImageNet photos (dogs, cars, food, …). It already knows
how to see; we only teach it *our* 65 items.

![](img/training.svg)

* **Stage A — head only.** The body is frozen. Only the new last layer learns
  (5 rounds over the photos — "epochs"). Fast, and already decent.
* **Stage B — fine-tuning.** The top part of the body (from block 10 on,
  ~2.8 million weights) is unfrozen and learns too, with a small learning rate
  that slowly shrinks (cosine decay). This adapts the "eyes" to groceries.

Tricks that help with a small, uneven dataset:

| Trick | Why |
| --- | --- |
| **Augmentation** — random flip, small rotation, zoom, shift, brightness, contrast | The model sees a slightly different photo every round, so it learns the item, not the exact picture |
| **Class weights** | Apple has 576 photos, Asparagus 35. Rare classes count more so they are not ignored |
| **Label smoothing** (5%) | Stops the model from becoming over-confident |
| **Dropout** (30%) | Randomly hides features while training, so it cannot rely on one clue |
| **Early stopping + best checkpoint** | Keeps the version that did best on validation photos, not the last one |

Everything ran on a 4-core laptop CPU (no graphics card): about 6 minutes per
round, **98 minutes in total** for 5 + 10 rounds. Validation accuracy went from
75% after the first round to 86% at the end of stage A and **95.3%** after
fine-tuning.

## From laptop model to phone model

The trained Keras model is converted to **TensorFlow Lite** (`ml/export_tflite.py`)
in three versions — full size, half size (16-bit) and quarter size (8-bit
weights). Each one is tested on all test photos; the smallest one that loses
less than half a point of accuracy is put into the app.

# Part 3 — The app

| Screen | What it does |
| --- | --- |
| **Scan** | Take a photo, choose one, or try a bundled sample photo |
| **Result** | Photo, answer + local name (e.g. *Seb*), confidence bar, top-3, "Not sure" state, storage tip, nutrition, add to list, correct it |
| **History** | Last 60 scans with thumbnails; your corrections are marked |
| **List** | Shopping list; scans add to it, you can type items too |
| **How it works** | This document in short, the model's test numbers, all 65 items, credits |

Code layout and how to rebuild everything: see **Project structure**.

# Part 4 — Limits (honest list)

1. **It only knows 65 items.** Show it a shoe and it will still pick the
   closest grocery — usually with low confidence, so "Not sure".
2. **Real-life accuracy is lower than 95.6%.** On photos from a *different
   shop visit* the model is right about 89% of the time (Eval report, section 6).
3. **Shop photos from Sweden and Germany.** Local brands, desi vegetables
   (karela, bhindi, tinda…) and kitchen photos are new to it. Expect lower
   accuracy there until we add our own photos.
4. **One item per photo.** It names one thing, it does not find many items in
   a picture (that would be *object detection*, a bigger project).
5. **Pantry classes = packaging.** It recognises "a coffee pack", not the brand
   or the exact product.
6. **Nutrition values are typical, rounded values** — packaged foods vary.
