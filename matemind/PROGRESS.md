# MateMind — progress checklist

A premium chess app: Pass & Play, vs Computer, Train, and online games with
friends. This file is the source of truth for "where are we?" — tick items
as they land on `main`.

## Phase 1 — Board, rules, Pass & Play
- [x] Flutter project (`com.skyvela.MateMind`), chess rules package (MIT)
- [x] Game logic: legal moves, check, mate, stalemate, castling, en passant,
      promotion, threefold, 50-move, insufficient material, undo, resign, draw
- [x] Rule tests (`test/chess_game_test.dart`)
- [x] App theme and home screen
- [x] Board widget: tap + drag to move, legal-move dots, last move, check glow
- [x] Promotion picker
- [x] Pass & Play screen: player bars, captured pieces, move list, undo,
      flip, resign, draw, game-over dialog
- [x] Debug APK builds; screenshots via `flutter test tool/screenshots_test.dart`
- [ ] Try it on a real phone (needs the user's device)

## Phase 2 — Play vs computer
- [ ] Own Dart engine (alpha-beta search, runs in a background isolate)
- [ ] 5 levels: Beginner, Easy, Medium, Hard, Master — named bots
- [ ] Hints, undo vs computer

## Phase 3 — Design polish
- [ ] Piece slide animations, sounds, haptics
- [ ] Board and piece themes, settings screen
- [ ] Chess clocks (1/3/5/10 min)

## Phase 4 — Train
- [ ] Coach bubble after each move (Great / Good / Inaccuracy / Mistake /
      Blunder + "X was better because ...") — off during online games
- [ ] Bot reactions with personality
- [ ] Game review with accuracy
- [ ] Puzzles (Lichess puzzle DB, CC0) and openings trainer

## Phase 5 — Online (Supabase project `yezwrgqoiohavcvxgtaw`)
- [ ] Login, profiles, friends
- [ ] Invites + push (Whenly-style outbox → edge function → FCM)
- [ ] Live games over Realtime, server-side move check (edge function)
- [ ] Reactions and quick chat between players; clocks; reconnect

## Phase 6 — Play Store
- [ ] Rotate the Firebase service account key (it was pasted in chat)
- [ ] Icon, splash, store listing, privacy policy, signing, release

## Credits to show in the app
- Chess rules: `chess` package by David Kopec (MIT)
- Pieces: `chess_vectors_flutter` (MIT), based on Wikimedia Commons pieces
  by Colin M.L. Burnett — confirm licence wording before release
