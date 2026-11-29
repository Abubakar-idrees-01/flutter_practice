# Flutter Practice

This repository contains my Flutter learning and practice work.

I started learning Flutter from the beginning as part of my App Development course. I learn by building real apps instead of only following tutorials: each app below taught me something new about Dart, Flutter, backends or machine learning on the phone.

## My Apps

| App | What it does | Built with | Folder | Status |
| --- | ------------ | ---------- | ------ | ------ |
| **Whenly** | Shared tasks and reminders for groups (class, family, team): deadlines, reminders, alarms that ring, roles and moderation | Flutter, Supabase, Firebase Cloud Messaging | [`whenly/`](whenly/README.md) | Getting ready for the Play Store |
| **MateMind** | Chess app: my own chess engine in Dart, 5 bots, a coach that explains every move, puzzles, openings and online play with friends | Flutter, Dart, Supabase | [`matemind/`](matemind/README.md) | Building |
| **GroceryMind** | Point the phone at groceries and it names them (65 items), offline, with local names, storage tips, nutrition and a shopping list | Flutter, TensorFlow Lite, MobileNetV3 | [`grocery_mind_app/`](grocery_mind_app/README.md) | Building |
| **SkinSight** | Compares a photo of a skin rash with chickenpox, measles, mpox and healthy skin, offline. A study project, not a diagnosis | Flutter, TensorFlow Lite, MobileNetV3 | [`Infectious Skin Disease/`](Infectious%20Skin%20Disease/README.md) | Building |

Each app folder has its own README with how to run it, and the AI apps have full guides (how it works, eval report, user guide) in their `docs/` folder.

### Results so far

- **GroceryMind:** 95.6% accuracy on 989 test photos (98.6% with the right answer in the top 3), 6.2 MB model on the phone.
- **SkinSight:** 91.6% accuracy on 677 test pictures (5-fold cross-validation). The dataset turned out to be mostly duplicate photos, so every test keeps copies apart.

## Small Practice Apps (planned)

| Project       | Description                        | Status   |
| ------------- | ---------------------------------- | -------- |
| Hello Flutter | First Flutter application          | Learning |
| Profile Card  | Basic Flutter UI                   | Planned  |
| Calculator    | Practice layouts and user input    | Planned  |
| Todo App      | Practice state and lists           | Planned  |
| Student App   | Practice multiple screens and data | Planned  |

## App Ideas (for later)

| Idea              | Description                                                                                                                                                          | Status |
| ----------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| Watch Party Audio | Host phone plays a saved movie and sends its sound over Wi-Fi/hotspot to friends' phones, each with their own earbuds. Main challenge: keeping sound in sync with the video. Netflix-type apps block audio capture, so it uses its own video player. | Idea   |

## What I Am Learning

- [x] Dart basics
- [x] Flutter project structure, widgets and the widget tree
- [x] Stateless and Stateful widgets
- [x] Layouts: rows, columns, containers, lists and grids
- [x] Buttons, text fields and forms
- [x] Navigation between screens
- [x] State management
- [x] Working with APIs and JSON (Supabase)
- [x] Local storage
- [x] Push notifications
- [x] Running an AI model on the phone (TensorFlow Lite)
- [x] Building Android apps (release APKs)
- [ ] Testing my apps on a real phone
- [ ] Publishing an app on the Play Store

## Setup

I work on Linux Mint with:

- Flutter SDK and Dart
- Android Studio and the Android SDK (emulator: Pixel 7)
- VS Code
- Python with TensorFlow, for training the AI models

## Goal

The goal is to understand Flutter properly by building real applications, and to grow from practice apps to apps that people can actually use.

This repository is updated as I learn new concepts and build new projects.

## Author

Abubakar Idrees

BS Data Science Student
The Islamia University of Bahawalpur
