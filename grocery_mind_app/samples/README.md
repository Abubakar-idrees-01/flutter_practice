# Sample photos for testing GroceryMind

40 real shop photos from the **test** set — the model never saw them while learning. They were picked at random (one per class), not chosen because the model gets them right.

## How to test

1. Copy this folder to your phone (USB, Google Drive or WhatsApp to yourself).
2. Open GroceryMind → **Choose from gallery** → pick a photo.
3. Compare with the table below. Or point the camera at the photo on your laptop screen.

The model (threshold 68%) gets **40 of 40** right on the laptop. 'Sure' = the app answers; 'Not sure' = the app asks you to pick.

| # | File | Really is | Model says | Confidence | App shows |
|---|------|-----------|-----------|-----------:|-----------|
| 1 | `01_juice.jpg` | Juice | ✅ Juice | 100% | answer |
| 2 | `02_plant_milk.jpg` | Plant Milk | ✅ Plant Milk | 100% | answer |
| 3 | `03_sour_milk.jpg` | Sour Milk | ✅ Sour Milk | 91% | answer |
| 4 | `04_yoghurt.jpg` | Yoghurt | ✅ Yoghurt | 100% | answer |
| 5 | `05_apple.jpg` | Apple | ✅ Apple | 100% | answer |
| 6 | `06_avocado.jpg` | Avocado | ✅ Avocado | 100% | answer |
| 7 | `07_banana.jpg` | Banana | ✅ Banana | 100% | answer |
| 8 | `08_kiwi.jpg` | Kiwi | ✅ Kiwi | 100% | answer |
| 9 | `09_mango.jpg` | Mango | ✅ Mango | 100% | answer |
| 10 | `10_nectarine.jpg` | Nectarine | ✅ Nectarine | 100% | answer |
| 11 | `11_orange.jpg` | Orange | ✅ Orange | 100% | answer |
| 12 | `12_papaya.jpg` | Papaya | ✅ Papaya | 85% | answer |
| 13 | `13_pear.jpg` | Pear | ✅ Pear | 100% | answer |
| 14 | `14_pineapple.jpg` | Pineapple | ✅ Pineapple | 100% | answer |
| 15 | `15_plum.jpg` | Plum | ✅ Plum | 100% | answer |
| 16 | `16_watermelon.jpg` | Watermelon | ✅ Watermelon | 99% | answer |
| 17 | `17_candy.png` | Candy | ✅ Candy | 100% | answer |
| 18 | `18_canned_beans.png` | Canned Beans | ✅ Canned Beans | 60% | Not sure |
| 19 | `19_canned_fish.png` | Canned Fish | ✅ Canned Fish | 85% | answer |
| 20 | `20_cereal.png` | Cereal | ✅ Cereal | 100% | answer |
| 21 | `21_chocolate.png` | Chocolate | ✅ Chocolate | 100% | answer |
| 22 | `22_flour.png` | Flour | ✅ Flour | 100% | answer |
| 23 | `23_honey.png` | Honey | ✅ Honey | 86% | answer |
| 24 | `24_nuts.png` | Nuts | ✅ Nuts | 100% | answer |
| 25 | `25_pasta.png` | Pasta | ✅ Pasta | 89% | answer |
| 26 | `26_rice.png` | Rice | ✅ Rice | 100% | answer |
| 27 | `27_soda.png` | Soda | ✅ Soda | 100% | answer |
| 28 | `28_spices.png` | Spices | ✅ Spices | 99% | answer |
| 29 | `29_sugar.png` | Sugar | ✅ Sugar | 100% | answer |
| 30 | `30_tea.png` | Tea | ✅ Tea | 29% | Not sure |
| 31 | `31_asparagus.jpg` | Asparagus | ✅ Asparagus | 99% | answer |
| 32 | `32_bell_pepper.jpg` | Bell Pepper | ✅ Bell Pepper | 100% | answer |
| 33 | `33_carrot.jpg` | Carrot | ✅ Carrot | 100% | answer |
| 34 | `34_cucumber.jpg` | Cucumber | ✅ Cucumber | 100% | answer |
| 35 | `35_ginger.jpg` | Ginger | ✅ Ginger | 96% | answer |
| 36 | `36_leek.jpg` | Leek | ✅ Leek | 100% | answer |
| 37 | `37_mushroom.jpg` | Mushroom | ✅ Mushroom | 100% | answer |
| 38 | `38_potato.jpg` | Potato | ✅ Potato | 100% | answer |
| 39 | `39_tomato.jpg` | Tomato | ✅ Tomato | 100% | answer |
| 40 | `40_zucchini.jpg` | Zucchini | ✅ Zucchini | 99% | answer |

Photos: Grocery Store Dataset (Klasson et al., MIT) and Freiburg Groceries Dataset (Jund et al., no published licence — study use only).
