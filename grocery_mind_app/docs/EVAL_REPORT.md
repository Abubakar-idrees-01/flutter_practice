---
title: GroceryMind — eval report
subtitle: How good is the model, where does it fail, and can we trust it on a phone?
date: November 2026
---

# Summary

| Question | Answer |
| --- | --- |
| How often is the first guess right? | **95.5%** of 989 test photos |
| How often is the right answer in the top 3? | **98.6%** |
| Fair across rare and common items? (macro-F1) | **96.2%** |
| Harder test: photos from a *different shop visit* | **89.4%** on fruit, vegetables, dairy & drinks (vs 99.1% on the normal test) |
| "Not sure" threshold | **68%** confidence |
| With the threshold: answered / right when answered | 94.5% answered, **98.0%** of those right |
| Mistakes turned into "Not sure" | 56.8% of all mistakes |
| Phone model | fp16 TFLite, **6.16 MB**, 13.1 ms per photo on this laptop's CPU, same answer as the laptop model on 100.0% of photos |

> **In one sentence:** on photos like the ones it learned from, GroceryMind names the item correctly about 96 times out of 100 and has the right answer in its top 3 about 99 times out of 100. On a truly new shop visit it drops to about 89 — that is the more realistic number for your own photos.

# 1. What was tested, and how

* **Data:** 9,890 photos of 65 classes, split 70 / 20 / 10 (train 6,923 · validation 1,978 · test 989).
* **Training** only sees the train photos. **Validation** photos pick the best epoch and the "Not sure" threshold. **Test** photos are used once, for the numbers in this report.
* **Caution — why test scores look good:** the dataset's split is random, so photos taken in the same shop on the same day can land in both train and test. That makes the test easier than real life. Section 6 measures this with a stricter split.
* **Model:** MobileNetV3-Large (ImageNet), stage A 5 epochs head-only, stage B 10 epochs fine-tuning from `expanded_conv_10`. Training took 98 minutes on a 4-core laptop CPU.

![](../ml/artifacts/eval/main/learning_curve.png)

In stage A, training accuracy (blue) sits *below* validation (orange): training photos are augmented — flipped, zoomed, darkened — so they are harder. Fine-tuning gives validation a big boost (86% → 95.3%). By the end, training accuracy is 99.9% while validation levels off near 95%: the model has started to memorise its training photos (mild overfitting). More rounds would not help much — **more and more varied photos would.**

# 2. Accuracy by category and by item

| Category | Classes | Test accuracy |
| --- | ---: | ---: |
| Fruit | 20 | 97.9% |
| Vegetables | 16 | 100.0% |
| Dairy & Drinks | 6 | 100.0% |
| Pantry | 23 | 91.3% |

![](../ml/artifacts/eval/main/category_confusion.png)

The model almost never confuses a *kind* of thing (a fruit for a packet). Most mistakes happen **inside** a category — between items that really do look alike.

![](../ml/artifacts/eval/main/per_class_recall.png)

**Weakest items** (recall = share of that item's test photos named correctly):

| Item | Category | Recall | Precision | Test photos |
| --- | --- | ---: | ---: | ---: |
| Pomegranate | Fruit | 67% | 100% | 6 |
| Chocolate | Pantry | 68% | 84% | 31 |
| Spices | Pantry | 75% | 94% | 20 |
| Nuts | Pantry | 76% | 93% | 17 |
| Mandarin | Fruit | 86% | 100% | 14 |
| Cooking Oil | Pantry | 86% | 100% | 14 |
| Peach | Fruit | 88% | 100% | 8 |
| Vinegar | Pantry | 88% | 100% | 16 |

Small classes have only 3–9 test photos, so one photo moves recall by 10–30 points — read single-item numbers with care.

# 3. What it mixes up

![](../ml/artifacts/eval/main/confusions.png)

Top mix-ups: **Mandarin → Orange** (2); **Pomegranate → Apple** (2); **Chocolate → Cake** (2); **Chocolate → Candy** (2); **Chocolate → Coffee** (2); **Cooking Oil → Canned Beans** (2).
 89% of all mistakes are in **Pantry**: packets of chocolate, candy, cake and coffee share shapes, colours and shop shelves, and the Freiburg photos are small (224 px) and often show several products. In fruit and vegetables the few mistakes are true look-alikes (mandarin vs orange, a red pomegranate vs a red apple).

![](../ml/artifacts/eval/main/mistakes.png)

# 4. Knowing when it does not know

![](../ml/artifacts/eval/main/threshold.png)

Raising the threshold makes the app answer less often but be right more often. The threshold is chosen on **validation** photos as the lowest value where answered photos are right at least 98% of the time: **68%**. On the **test** photos that means: 94.5% answered, 98.0% of those right, and 56.8% of all mistakes become an honest "Not sure" with the right answer usually among the three buttons.

![](../ml/artifacts/eval/main/calibration.png)

Calibration checks whether "80% sure" really means right 80% of the time. The expected calibration error is **1.2%** — the closer the blue line is to the diagonal, the more the confidence bar can be trusted.

# 5. Robustness — damaged photos

![](../ml/artifacts/eval/main/robustness_examples.png)

![](../ml/artifacts/eval/main/robustness.png)

| Damage | Accuracy | Change | Top-3 |
| --- | ---: | ---: | ---: |
| original | 95.5% |  | 98.6% |
| darker (-40%) | 94.6% | -0.9 | 98.0% |
| brighter (+40%) | 94.9% | -0.6 | 98.7% |
| blurry | 88.2% | -7.4 | 95.5% |
| tilted 20° | 93.9% | -1.6 | 98.5% |
| heavy JPEG (q=20) | 91.4% | -4.1 | 97.4% |
| item smaller (60%) | 82.0% | -13.6 | 93.5% |
| sensor noise | 85.2% | -10.3 | 94.0% |
| less colour (-60%) | 87.4% | -8.2 | 96.3% |

Biggest weakness: **item smaller (60%)** and **sensor noise**. Training used random brightness, contrast, zoom and small rotations, which is why those cost little. Advice in the app ("fill the frame", "good light") targets the weak spots.

# 6. The harder test: a new shop visit

The Grocery Store Dataset authors published their own split, where the test photos were taken on **different shop visits** than the training photos. We trained a second model (same recipe) on that split and tested it on those photos. Pantry (Freiburg) photos keep the random split, so only the fruit / vegetable / dairy & drinks numbers are compared.

| Test | Fruit, veg, dairy & drinks accuracy | Test photos |
| --- | ---: | ---: |
| Normal random split (the app's model) | 99.1% | 543 |
| New shop visit (official split) | **89.4%** | 2485 |

The gap (9.7 points) is the "same day, same shop" bonus of the random split. **Expect numbers closer to the second row on your own photos** — and lower again for items, brands and kitchens the model has never seen.

# 7. Phone vs laptop — is the app's model the same model?

Keras (laptop) model accuracy: 95.5%.

| TFLite version | Size | Accuracy | Top-3 | Same first answer as laptop | Biggest score difference | ms / photo (laptop CPU) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| fp32 | 12.17 MB | 95.5% | 98.6% | 100.0% | 0.000 | 13.5 |
| fp16 ✅ | 6.16 MB | 95.5% | 98.6% | 100.0% | 0.024 | 13.1 |
| dynamic | 3.36 MB | 95.2% | 98.7% | 99.3% | 0.374 | 42.3 |

✅ = shipped in the app: the smallest version that loses at most 0.2 points and gives the same first answer as the laptop model on at least 99.5% of photos.

**Preprocessing:** the app prepares photos in Dart, training did it in Python. The app's test suite feeds the same photos to both and compares all 150,528 numbers:

| Photo | Mean difference (0–255 scale) |
| --- | ---: |
| square JPEG 348 px | 2.86 |
| portrait JPEG 348×464 | 2.54 |
| Freiburg PNG with grey bars | 1.78 |
| large JPEG 1400 px | 1.48 |

The leftover difference comes from different JPEG decoders and is far smaller than the random brightness changes the model was trained to ignore (section 5).

## On a real Android device

The release APK was installed on an Android emulator (sdk_gphone16k_x86_64 (Android 17)) and a script (`ml/device_check.py`) scanned all bundled sample photos through the app's own screens, reading the answers from Android's accessibility tree:

| Check | Result |
| --- | --- |
| Same first answer as the laptop | **15 / 15** |
| Same top-3 in the same order | 14 / 15 |
| Biggest difference in a shown percentage | 9 points |
| Median time per scan (decode + prepare + model) | 609 ms on the emulator |

Confident answers (99%) were identical. The few-point differences appear only on photos the model is unsure about, where the tiny Dart-vs-Python resize difference above is enough to move a score; the first answer never changed. The emulator ran on a laptop that was busy training at the same time, so a real phone should be faster.

<div class="shots"><img src="img/screens/emulator_result.png" alt="Result on the Android emulator"></div>

# 8. Conclusions and next steps

1. **Good enough to demo and to learn from**: high top-3, and the "Not sure" rule turns most mistakes into a choice of three.
2. **Real-world accuracy will be lower** than the headline number — see section 6.
3. **Best next step: our own photos.** 30–50 phone photos per item in Pakistani shops and kitchens, plus local items (karela, bhindi, tinda, local brands). The History screen already collects corrections.
4. **Licence:** replace the Freiburg pantry photos before selling the app (see Licences).
5. **Model ideas:** a bigger input (e.g. 260 px EfficientNet) for fine-grained look-alikes; test-time flip averaging; a GPU (e.g. free Google Colab) would allow longer training.
