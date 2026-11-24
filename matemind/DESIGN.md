# MateMind design

**Idea:** a night tournament hall. Ink-blue room, ivory type, wood boards,
and one brass colour that always means "do this". It should feel like a
game you hold, not a form you fill in.

## Rules
- Build screens from `lib/ui/kit.dart`, never from raw Material widgets:
  `GameScaffold` + `GameHeader`, `Panel`, `GameButton`, `GameIconButton`,
  `PillSelector`, `Eyebrow`, `Tag`, `StatusCard`, `GameDock`,
  `confirmDialog` / `GameDialog`.
- **One brass `GameButton` per screen** (the main action). Everything else
  is `secondary`. Red (`danger`) only for resign / leave / delete.
- **Mode colours** (`AppColors.bots/online/train/pass/gold`) tint the room
  glow, tile gradients and the art of that mode. Don't use them for text
  blocks.
- **No icon-in-a-tinted-square rows.** Rows lead with a portrait, a mini
  board, a result badge or nothing.
- **Pictures are pieces.** Mode tiles and empty states use `PieceArt`; bots
  use `BotAvatar` (their piece on their colours); people use
  `UserPortrait` / `SidePortrait`.
- Type: `AppText.display` (Fraunces) for names, titles, big numbers;
  Manrope for everything else; `AppText.numbers` for clocks and ratings
  (fixed-width digits); `AppText.eyebrow` for small capitals above groups.
- Radii: tiles 20–24, buttons 16, chips 12. Spacing steps 4/8/12/16/22.
- Whose turn: brass ring on the portrait + lit (ivory) clock. No "To move"
  pills.

## Art (all generated, no licences)
- `tool/make_art.py` → board textures and grain in `assets/art/`.
- `tool/make_icon_test.dart` + `tool/make_icon.py` → launcher icons and
  `store/play_icon_512.png`.
- Screenshots of every screen: `flutter test tool/screenshots_test.dart`
  (→ `build/screenshots/`).
