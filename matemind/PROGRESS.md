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
- [x] Own Dart engine (`lib/engine/`): 0x88 board, perft-tested move
      generation, alpha-beta + transposition table + null move + LMR +
      quiescence; runs in a background isolate. ~8–9 plies in 1.5 s.
- [x] 5 bots (`lib/game/bots.dart`): Pip ~400, Rosa ~800, Atlas ~1200,
      Viktor ~1600, Nova ~2000. Weaker bots pick among near-best moves
      (exponential weighting) plus occasional blunders; Nova varies openings.
- [x] Bot select screen (opponent + White/Random/Black)
- [x] Shared `GameScreen` for Pass & Play and vs bot: thinking badge,
      hint arrow, undo takes back both moves, bot accepts/declines draws
- [x] Small opening book so bots play real openings (Phase 4 openings)
- [ ] Try vs-bot speed on a real phone (Nova's 2 s budget)

## Phase 3 — Design polish
- [x] Pieces slide to their squares, captured pieces fade (castling,
      en passant, promotion and undo animate too)
- [x] Own sound effects (`tool/make_sounds.py`, no licences needed): move,
      capture, castle, check, promote, start, win, end, low time
- [x] Vibration per move type (light / medium / heavy at game end)
- [x] Settings screen, saved on the phone: 6 board themes, 4 piece colour
      styles, legal-move dots, coordinates, always-queen, turn board in
      Pass & Play, sounds, vibration, animations, credits and licences
- [x] Chess clocks: no clock, 1, 3, 3|2, 5, 10, 15|10. Start after White's
      first move, increments, low-time warning, time-out (draw if the winner
      has only a king), pause when the app is hidden or Settings is open,
      bots think faster when their clock is low
- [x] Pass & Play setup sheet and clock choice on the bot screen
- [ ] Check sound timing and volume on a real phone

## Phase 4 — Train
- [x] Coach (`lib/coach/`): judges every move — Book / Best / Excellent /
      Good / Inaccuracy / Mistake / Blunder — and explains why in plain
      words (allows mate, missed mate, hangs a piece, missed fork, wins
      material, strong check). Before/after searches are depth-matched.
- [x] Live coach bubble in games on this phone, with "Try again" and
      "Show me"; toggle in the app bar and Settings. (Must stay OFF in online
      games — Phase 5.)
- [x] Reactions: emojis and quick phrases in speech bubbles for both
      players; bots with personalities (greetings, reacting to your
      blunders and good moves, their own captures/checks/mates, last words
      in the result dialog, draw replies)
- [x] Saved games (last 50) + Game review: accuracy per player (Lichess
      formula), counts per verdict, score graph, step through moves, see
      the better move on the board
- [x] 3,300 rated puzzles from the Lichess database (CC0), 400–2600,
      Elo puzzle rating, streaks, hint, retry, solution
      (`tool/make_puzzles.py` rebuilds the set)
- [x] 17 openings (7 for White, 10 for Black): trainer that plays the
      other side, takes back wrong moves and shows an arrow after two
      tries; learned openings saved. The same lines are the bots' opening
      book and make the coach say "Book move".
- [x] Train hub: Puzzles, Openings, My games, Play with the coach
- [ ] Try the coach and review speed on a real phone

## Phase 5 — Online (Supabase project `yezwrgqoiohavcvxgtaw`)
- [x] Database (`supabase/migrations/20261124000000_online_play.sql`):
      profiles with usernames and Elo ratings, friends, challenges, games,
      reactions (fixed emojis/phrases only, rate-limited), push outbox,
      every-minute upkeep (time-outs of players who left, old challenges).
      Tables are read-only for players; every change goes through a
      checked function.
- [x] `game` edge function: checks every move with chess.js (illegal,
      out-of-turn and stale moves refused), finds mate/draws; the database
      runs the clocks (starts after White's first move, increment, 300 ms
      network allowance) and ratings
- [x] `push` edge function (Whenly-style outbox → FCM): challenges,
      accepted/declined, "your move" in games without a clock, results
- [x] App: Play Online → create account / sign in → lobby (rating card,
      challenges, games, friends with online dots, requests, recent
      results), challenge sheet (colour + clock), live game screen (clocks
      from the server, draw offers, abort before both moved, resign,
      reactions, reconnecting banner, refresh on resume), result dialog with
      rating change, rematch, review afterwards. Coach is OFF online.
- [x] Change username, sign out, delete account (Play Store rule)
- [x] Android: INTERNET + notification permissions, Firebase plugin,
      "Games" notification channel; a tapped notification opens the game
- [x] Tests: 10 widget tests with a fake server (`test/fakes/`); live
      backend test `tool/online_live_test.py` (43 checks, incl. a real
      time-out) and `tool/realtime_live_check.dart` — both passed
      2026-11-24 (they need two throwaway accounts that are friends)
- [ ] **User:** Supabase dashboard → Authentication → Sign In / Providers →
      Email → turn OFF "Confirm email" (until then sign-up asks players to
      confirm by email, and Supabase's free mailer sends only a few an hour)
- [ ] **User:** set the push secret (command just below)
- [ ] Try two phones against each other (sign-up, challenge, push, clocks)

Push secret, run once from the `matemind` folder:

    supabase secrets set --remote=yezwrgqoiohavcvxgtaw FCM_SERVICE_ACCOUNT="$(cat ~/Downloads/matemind-ca801-firebase-adminsdk-fbsvc-6ba7ef0439.json)"

## Redesign (2026-11-25) — see DESIGN.md
- [x] Design kit `lib/ui/` (buttons with a lip, lit panels, header,
      selectors, dock, dialogs), Fraunces + Manrope fonts (OFL)
- [x] Board: generated wood/marble textures (`tool/make_art.py`), frame,
      piece shadows; bot portraits; mode colours
- [x] Every screen moved to the kit: home lobby, game, bots, Pass & Play,
      online (sign-up, lobby, challenge, game), train hub, puzzles,
      openings (mini boards), trainer, review, my games, settings
- [x] App icon (dark knight on brass), adaptive icon, ink splash
      (`tool/make_icon_test.dart` + `tool/make_icon.py`)
- [ ] Look at it on a real phone (emoji, fonts, speed of textures)

## Phase 6 — Play Store
- [ ] Rotate the Firebase service account key (it was pasted in chat)
- [x] Icon and splash (store icon: `store/play_icon_512.png`)
- [ ] Store listing, screenshots, privacy policy, signing, release

## Credits to show in the app
- Chess rules: `chess` package by David Kopec (MIT)
- Pieces: `chess_vectors_flutter` (MIT), based on Wikimedia Commons pieces
  by Colin M.L. Burnett — confirm licence wording before release
- Puzzles: Lichess puzzle database (CC0) — credited in Settings → Credits
- Fonts: Fraunces and Manrope (SIL OFL, licence files in assets/fonts)
