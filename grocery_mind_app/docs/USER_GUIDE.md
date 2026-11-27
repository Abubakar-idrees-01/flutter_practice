---
title: GroceryMind — user guide
subtitle: Install it, scan your first item, test it with the sample photos
date: November 2026
---

# Install on an Android phone

1. Copy `app-arm64-v8a-release.apk` (in `grocery_mind_app/app/build/app/outputs/flutter-apk/`) to the phone (USB cable, Google Drive, or
   WhatsApp it to yourself).
2. Tap the file. Android asks to **allow installs from this source** — allow it
   once (Settings → Apps → Special access → Install unknown apps).
3. Tap **Install**, then **Open**.

> Developer route: phone in **USB debugging** mode, plug it in, then in
> `grocery_mind_app/app` run `flutter run --release`.

The app needs **no internet** and **no account**. The first time you tap
"Take a photo", Android asks for camera permission.

# Scan something

<div class="shots">
<img src="img/screens/1_home.png" alt="Scan screen">
<img src="img/screens/2_result.png" alt="A sure answer">
<img src="img/screens/3_not_sure.png" alt="Not sure">
</div>

1. Open the **Scan** tab.
2. Tap **Take a photo** (or **Choose from gallery**).
3. Wait a moment — the answer appears.

What you see:

| Part | Meaning |
| --- | --- |
| **Big name + Urdu name** | The answer, e.g. *Apple — Seb* |
| **"94% sure" bar** | How sure the model is |
| **Top 3 guesses** | The three best scores |
| **"Not sure" (yellow card)** | The best score was too low to trust. Tap the right item from the three, or "Something else…" |
| **How to store / Nutrition** | Storage tip and typical values per 100 g |
| **Add to shopping list** | Puts the item on the **List** tab |
| **Wrong? Pick the right item** | Correct the app; it is saved in **History** |

# Tips for good results

1. **One kind of item** in the photo.
2. **Fill the frame** — get close.
3. **Good light**, no strong shadows or glare on plastic.
4. **Keep it in the middle** — the app looks at the centre square of the photo.
5. Packets: show the **front** of the pack.

# Test it yourself with the sample photos

There are two easy ways — neither needs real groceries.

**A. Built-in samples.** On the Scan tab tap **"No groceries nearby? Try a
sample photo"** and pick one of the 15 photos.

**B. The `samples/` folder (40 photos).**

1. Copy `grocery_mind_app/samples/` to the phone.
2. **Choose from gallery** → pick a photo.
3. Compare with the table in `samples/README.md`, which lists what each photo
   really is and what the model says (including the ones it gets wrong — they
   were picked at random, not cherry-picked).

**C. Camera on the laptop screen.** Open a sample photo full-screen on the
laptop and point the phone camera at it. This is harder for the model
(screen glare, moiré), so a few more "Not sure" answers are normal.

**D. Real groceries.** The most honest test. Fruit and vegetables should work
well; packets of brands it has never seen (e.g. Pakistani brands) will be
harder — see "Limits" in *How it works*.

# Other screens

<div class="shots">
<img src="img/screens/2b_result_info.png" alt="Info card and top 3">
<img src="img/screens/4_history.png" alt="History">
<img src="img/screens/6_about.png" alt="How it works">
</div>

* **History** — your last 60 scans with small photos. Corrected scans say
  "You corrected it · model said …". Bin icon clears it.
* **List** — type items or add them from scans. Tick to mark as bought; swipe
  left to delete; "Clear ticked" removes bought items.
* **ⓘ How it works** — short explanation, the model's test scores, and all 65
  items it knows (tap one for its info card).

# Troubleshooting

| Problem | Fix |
| --- | --- |
| "Camera permission is off" | Settings → Apps → GroceryMind → Permissions → Camera → Allow |
| Lots of "Not sure" | Closer photo, more light, one item, plain background |
| Wrong answer with high confidence | Tap "Wrong?" and pick the right item — and tell the developer which item |
| "Model failed to load" | Reinstall the APK; the model file is inside it |
| App is slow on a very old phone | Normal for phones older than ~2017; scans still finish in under a second or two |

# Privacy

Photos are processed on the phone and never uploaded. History and the
shopping list are stored only on the phone and disappear if the app is
uninstalled.
