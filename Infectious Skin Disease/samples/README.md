# Sample pictures for testing SkinSight

20 pictures from the **test** part of fold 0: the app's model never saw them, or any copy of them, while learning. They were picked at random (5 per class), not because the model gets them right. Some show skin disease up close.

## How to test

1. Copy this folder to your phone (USB, Google Drive or WhatsApp to yourself).
2. Open SkinSight → **Choose from gallery** → pick a picture.
3. Compare with the table below. You can also point the camera at the picture on a laptop screen.

On the laptop the model gets **16 of 20** right. The app answers when the top score is at least 80%, otherwise it says **Not sure**.

| File | Really is | Model says | Score | App shows |
|------|-----------|-----------|------:|-----------|
| `chickenpox_1.jpg` | Chickenpox | ❌ Monkeypox | 86% | answer |
| `chickenpox_2.jpg` | Chickenpox | ✅ Chickenpox | 69% | Not sure |
| `chickenpox_3.jpg` | Chickenpox | ✅ Chickenpox | 55% | Not sure |
| `chickenpox_4.png` | Chickenpox | ❌ Normal | 64% | Not sure |
| `chickenpox_5.jpg` | Chickenpox | ❌ Monkeypox | 98% | answer |
| `measles_1.jpg` | Measles | ✅ Measles | 91% | answer |
| `measles_2.jpg` | Measles | ✅ Measles | 98% | answer |
| `measles_3.jpg` | Measles | ✅ Measles | 97% | answer |
| `measles_4.png` | Measles | ❌ Monkeypox | 85% | answer |
| `measles_5.jpg` | Measles | ✅ Measles | 90% | answer |
| `monkeypox_1.jpg` | Monkeypox | ✅ Monkeypox | 44% | Not sure |
| `monkeypox_2.jpg` | Monkeypox | ✅ Monkeypox | 96% | answer |
| `monkeypox_3.jpg` | Monkeypox | ✅ Monkeypox | 98% | answer |
| `monkeypox_4.jpg` | Monkeypox | ✅ Monkeypox | 98% | answer |
| `monkeypox_5.jpg` | Monkeypox | ✅ Monkeypox | 99% | answer |
| `normal_1.jpg` | Normal | ✅ Normal | 96% | answer |
| `normal_2.jpg` | Normal | ✅ Normal | 95% | answer |
| `normal_3.png` | Normal | ✅ Normal | 91% | answer |
| `normal_4.jpg` | Normal | ✅ Normal | 98% | answer |
| `normal_5.jpg` | Normal | ✅ Normal | 96% | answer |

Pictures: *Infectious Skin Disease Dataset* (web images; see docs/LICENCES.md).
