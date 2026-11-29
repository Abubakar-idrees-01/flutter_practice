---
title: SkinSight user guide
subtitle: Installing the app, checking a photo, and reading the answer
date: November 2026
---

> **SkinSight is not a doctor.** It is a student project that compares a photo
> with web pictures of chickenpox, measles and mpox. It can be wrong, and any
> other skin problem will still be shown as one of these. Always see a doctor
> about a rash.

# Install

1. Copy `app-arm64-v8a-release.apk` to the phone. Most phones from the last
   ~8 years are arm64. For a very old phone, use `app-armeabi-v7a-release.apk`.
2. Open the file on the phone. Android asks to allow installs from this source:
   allow it once.
3. Open **SkinSight**. It needs no internet and no account.

The first time, the app explains what it is and what it is not. Tick
**"I understand…"** and tap **Start**.

<div class="shots">
<img src="img/screens/0_welcome.png" alt="">
<img src="img/screens/1_home.png" alt="">
</div>
# Check a photo

1. Tap **Take a photo**, or **Choose from gallery** for a photo you already have.
2. Or tap **Try a sample picture** to see how it works with test pictures the
   model never saw while learning.
3. Wait a moment. The result screen opens.

**For a useful photo:**

* Get close, so the spots fill most of the picture.
* Hold still and tap the screen to focus. Blurry photos are guessed badly.
* Use daylight, with no flash and no filters.
* Keep the rash in the middle. The app only looks at the centre square.

# Read the answer

<div class="shots">
<img src="img/screens/2_result.png" alt="">
<img src="img/screens/2_result_more.png" alt="">
<img src="img/screens/3_not_sure.png" alt="">
</div>
* **"Looks most like …"** means one of the four classes is clearly ahead.
  The percentage is that class's share of the score.
* **"Not sure"** means none of the four is clearly ahead. This often happens
  with a blurry or far-away photo, or a rash that is none of the four. Try a
  closer, sharper photo.
* **All four scores** are always shown. They add up to 100% across these four
  only: 70% mpox does **not** mean a 70% chance of having mpox.
* **About … / What to do** gives plain facts and next steps.
* The **red box** lists signs that need medical help **now**, whatever the app says.
* **Saw a doctor? Note what they said** saves the doctor's answer next to the
  check in your history.

# History and Learn

<div class="shots">
<img src="img/screens/4_history.png" alt="">
<img src="img/screens/5_learn.png" alt="">
<img src="img/screens/6_measles.png" alt="">
</div>
* **History** keeps your last 50 checks with a small picture, on this phone
  only. Tap a check to add what the doctor said. Use the bin icon to delete
  everything.
* **Learn** has plain-language facts about chickenpox (*Lakra Kakra*), measles
  (*Khasra*) and mpox: signs, how they spread, what to do and when to get help.
* The **ⓘ** button on the Check screen explains how the app works and how
  accurate it was on test pictures.

# Privacy

* Photos are checked **on the phone**. Nothing is uploaded, and there is no
  account and no tracking.
* History is stored only on this phone. Uninstalling the app deletes it.

# Testing it yourself

The `samples/` folder has 20 test pictures (5 per class) and a table of what
the model says for each, right or wrong. Copy them to the phone, check them
with **Choose from gallery**, and compare. You can also point the camera at a
sample on a laptop screen. That is harder for the model (screen glare, moiré),
so expect more "Not sure".

# Problems

| Problem | Fix |
| --- | --- |
| "Camera permission is off" | Settings → Apps → SkinSight → Permissions → Camera → Allow |
| "Could not read this picture" | The file is not a normal photo (e.g. HEIC from some phones). Take a screenshot of it, or use the camera |
| Always "Not sure" | Get closer, use daylight, hold still. Or the rash may be none of the four |
| App says "Model failed to load" | Reinstall the APK; the model file is inside it |
