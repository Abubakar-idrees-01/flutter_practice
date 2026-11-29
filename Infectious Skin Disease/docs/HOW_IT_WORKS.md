---
title: How SkinSight works
subtitle: From a photo of a rash to four scores, explained step by step
date: November 2026
---

# The idea in one paragraph

SkinSight is a phone app that compares a photo of skin with pictures of three
infections that cause a rash (**chickenpox, measles and mpox**) and with
pictures of **healthy skin**. Inside it is a small **neural network**: a
program that learned what these four look like from about 1,400 labelled web
photos. The network is one file in the app (`skinsight.tflite`, 6 MB) and
runs **on the phone itself**. There is no internet and no server, and the
photo never leaves the phone.

![](img/pipeline.svg)

# Part 1: what happens when you check a photo

## Step 1: you give it a photo

From the camera or the gallery (`image_picker` package), at most 1600 px wide.

## Step 2: the photo is prepared

The network was trained on square 224 × 224 pictures, so every photo becomes
exactly that, **with the same steps as in training**
(`app/lib/services/preprocess.dart` copies `ml/prepare_data.py`):

1. **Turn it upright.** Phones store a "rotate me" note (EXIF) instead of
   rotating the pixels. The app applies it.
2. **Keep the centre square.** That's why the app says "keep the rash in the
   middle".
3. **Resize to 224 × 224.** It uses a linear resize for small photos and
   area-averaging for big camera photos, whichever matches Python's resize best
   (an app test checks this).
4. **Turn into numbers:** 224 × 224 × 3 colour values (0–255), which makes 150,528 numbers.

## Step 3: the network looks at it

The network is **MobileNetV3-Large**, a design Google made for phones. It is a
stack of layers, and each one looks for patterns in the output of the one before:

| Layers | What they notice (roughly) |
| --- | --- |
| first | edges, colour blobs |
| middle | textures: bumps, blisters, crusts, hair, fabric |
| last | larger shapes: a blister with a dip in the middle, a blotchy area |

At the end, the photo has been squeezed into **960 numbers**. A final layer
turns them into **4 scores**. It is the only part we built from scratch. A
*softmax* makes the scores positive and adds them up to 100%.

## Step 4: decide what to show

* The scores are **calibrated**: a *temperature* was fitted on the validation
  pictures so that "80%" is right about 80% of the time. It came out as
  T = 1.04, almost no change, so the model's own scores were already honest.
  It is built into the phone model anyway.
* If the top score is **at least 80%**, the app says "Looks most like …".
  Otherwise it says **"Not sure"**. A wrong confident answer is worse than an
  honest "not sure".
* All four scores are always shown, with the facts, the next steps and the
  signs that need help **now**.
* The app never shows "100%". It caps at 99%.

**Important:** the four scores always add up to 100%, even for a photo of
something completely different. The network has no "none of these" option.
That's the main reason the app keeps telling people to see a doctor.

# Part 2: how the network learned

![](img/training.svg)

## The data

The *Infectious Skin Disease Dataset* has two sub-sets of web photos,
`Dataset_1` (659 photos, 256 px) and `Dataset_2` (770 photos, 224 px), in four
folders: Chickenpox, Measles, Monkeypox and Normal.

## The surprise: most photos are there twice

Most pictures in `Dataset_2` are the **same pictures** as in `Dataset_1`:
resized, and sometimes cropped, flipped or stretched. If one copy is used for
training and the other for testing, the test only checks whether the model
*remembers* a picture. So before anything else, `ml/find_duplicates.py`
groups copies together:

1. **Fingerprint.** Each photo goes through MobileNetV3 (ImageNet weights, no
   training) and comes out as 960 numbers. Copies have almost the same
   numbers. All 8 flips and rotations are tried.
2. **Pixel check.** For similar pairs, one photo is shrunk and slid over the
   other. If they line up almost perfectly at some size and place, one is a
   crop of the other.
3. Photos that pass are put in one **group**. The 1,429 photos turned out
   to be only **681 different pictures**.
4. **18 photos** were the same picture filed under **two labels** (mostly
   chickenpox vs mpox), and one more group had the same problem. They were
   left out, because we can't know which label is right.

## Splitting: 5 folds by group

The groups, never single photos, are divided into **5 folds**. Each fold has
about the same mix of classes. Then the model is trained **5 times**. Each time,
one fold is the **test** set, a small part of the rest is **validation**, and
the rest is **training**. That way every picture is tested exactly once, by a
model that never saw it or any copy of it. Fold 0's model is the one in the app.

## Training (transfer learning)

MobileNetV3 was already trained by Google on 1.3 million everyday photos
(ImageNet), so it knows edges, colours and textures. We reuse that:

* **Stage A, head only (8 epochs).** The pre-trained part is frozen and only
  the new last layer learns. This is fast.
* **Stage B, fine-tune (up to 15 epochs).** The top part of the network also
  learns, with a small learning rate, so it adapts to skin. It stops early
  when the validation loss stops improving, and keeps the best epoch.
* **Augmentation.** Every training photo is randomly rotated (any angle,
  because a rash has no "up"), flipped, zoomed, shifted and made a little
  brighter, darker or more contrasted. Colour hue is never changed, because
  redness matters.
* **Class weights.** Measles and chickenpox have fewer pictures, so their
  mistakes count more during training.
* **Label smoothing (0.05).** The model is trained to be 95% sure instead of
  100%, so it doesn't become over-confident.

Each run takes about 20 minutes on a laptop CPU, with no GPU.

## Checking it

Over all 5 folds the model got **91.6%** of 677 test pictures right (each
fold between 87.6% and 93.4%). It finds 87% of chickenpox, 87% of measles,
89% of mpox and 97% of healthy-skin pictures. With the 80% threshold it
answers 82% of pictures and is right on 96% of those.

`ml/evaluate.py` measures accuracy, recall and precision per class (with 95%
ranges from bootstrapping), the confusion matrix, calibration and the
Not-sure threshold. `ml/robustness.py` repeats the test with darker, blurry,
tilted, compressed and colour-shifted photos. All of it is in the
**Eval report**.

## To the phone

`ml/export_tflite.py` converts the fold 0 model to TensorFlow Lite
(16-bit "fp16" weights, 6 MB, about 19 ms per photo on the laptop), builds the temperature into it, and checks it gives the
same answer as the original model on every test picture.

# Part 3: the app

| Screen | What it does |
| --- | --- |
| Welcome | Explains what SkinSight is and isn't; you must tick "I understand" |
| Check | Take a photo, choose one, or try a sample; tips for a good photo |
| Result | Verdict or "Not sure", all 4 scores, facts, next steps, urgent signs |
| History | Last 50 checks with thumbnails; note what the doctor said |
| Learn | Facts about chickenpox, measles and mpox (with Urdu names) |
| How it works | The model, its test numbers, its limits, privacy |

The texts per class are in `ml/content/condition_info.json`, based on public
health guidance (WHO, CDC, NHS). The model runs in a background isolate, so
the screen never freezes.
