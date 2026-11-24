// Renders app screens to PNG files with real fonts, for checking the design
// without a phone.
//
//   flutter test tool/screenshots_test.dart
//
// Pictures land in build/screenshots/ (or SHOT_DIR if set).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/board/board_art.dart';
import 'package:matemind/board/chess_board.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/game/chess_clock.dart';
import 'package:matemind/main.dart';
import 'package:matemind/online/online_api.dart';
import 'package:matemind/online/online_models.dart';
import 'package:matemind/screens/review_screen.dart';
import 'package:matemind/game/game_history.dart';
import 'package:matemind/settings/settings.dart';
import 'package:matemind/theme/app_theme.dart';

import '../test/fakes/fake_online_api.dart';

/// Flutter's own copy of Roboto and Material Icons, found by walking up from
/// the test runner (which lives inside the Flutter SDK).
final _fonts = () {
  var dir = File(Platform.resolvedExecutable).parent;
  while (!Directory('${dir.path}/bin/cache/artifacts/material_fonts').existsSync()) {
    dir = dir.parent;
  }
  return '${dir.path}/bin/cache/artifacts/material_fonts';
}();
final _outDir = Platform.environment['SHOT_DIR'] ?? 'build/screenshots';

Future<void> _loadFonts() async {
  // The app's own fonts, straight from assets/fonts.
  for (final (family, files) in [
    (appFont, ['Manrope-Medium', 'Manrope-SemiBold', 'Manrope-Bold', 'Manrope-ExtraBold']),
    (displayFont, ['Fraunces-SemiBold', 'Fraunces-ExtraBold', 'Fraunces-Black']),
  ]) {
    final loader = FontLoader(family);
    for (final name in files) {
      loader.addFont(File('assets/fonts/$name.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  }
  // Roboto as the fallback for anything else.
  final roboto = FontLoader('Roboto');
  for (final name in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold', 'Roboto-Black']) {
    roboto.addFont(File('$_fonts/$name.ttf').readAsBytes().then(ByteData.sublistView));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(File('$_fonts/MaterialIcons-Regular.otf').readAsBytes().then(ByteData.sublistView));
  await icons.load();
}

/// Saves what is on screen as [name].png.
Future<void> shot(WidgetTester tester, String name, {bool settle = true}) async {
  if (settle) {
    // Some things never stop moving (a bot's "thinking" dots), so run the
    // frames for a fixed while instead of waiting for stillness.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_rootKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

final _rootKey = GlobalKey();

Future<void> pumpApp(WidgetTester tester, {AppSettings? settings, OnlineApi? online}) async {
  tester.view.physicalSize = const Size(412, 915); // a typical Android phone
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(key: _rootKey, child: MateMindApp(settings: settings, online: online)),
  );
}

/// An online world with a few friends, a challenge and games.
FakeOnlineApi onlineWorld() {
  final api = FakeOnlineApi(signedInAs: 'me')
    ..addPlayer('me', 'anna_k', rating: 1284)
    ..addPlayer('bob', 'bobby', rating: 1312)
    ..addPlayer('cara', 'cara_plays', rating: 1150)
    ..addPlayer('dev', 'devmate', rating: 1420);
  api.friends.addAll(const [
    Friendship(requester: 'me', addressee: 'bob', accepted: true),
    Friendship(requester: 'cara', addressee: 'me', accepted: true),
    Friendship(requester: 'dev', addressee: 'me', accepted: false),
  ]);
  api.players['me'] = const PlayerProfile(id: 'me', username: 'anna_k', rating: 1284, games: 14, wins: 8, losses: 4, draws: 2);
  final done = api.addGame(white: 'me', black: 'cara');
  for (final m in ['e2e4', 'e7e5', 'f1c4', 'b8c6', 'd1h5', 'g8f6', 'h5f7']) {
    api.opponentMoves(done, m);
  }
  api.updateGame(done, (g) => g.copyWith(whiteRatingChange: 9, blackRatingChange: -9));
  final live = api.addGame(white: 'me', black: 'bob', control: const TimeControl(5));
  for (final m in ['d2d4', 'd7d5', 'c2c4', 'e7e6', 'b1c3', 'g8f6']) {
    api.opponentMoves(live, m);
  }
  api.addGame(
    white: 'cara',
    black: 'me',
    createdBy: 'cara',
    status: OnlineStatus.invited,
    control: const TimeControl(3, 2),
  );
  return api;
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    await BoardArt.load(_DiskBundle());
  });

  testWidgets('online sign up', (tester) async {
    await pumpApp(tester, online: FakeOnlineApi());
    await tester.tap(find.text('Play Online'));
    await shot(tester, 'online_signup');
  });

  testWidgets('online lobby', (tester) async {
    await pumpApp(tester, online: onlineWorld());
    await tester.tap(find.text('Play Online'));
    await shot(tester, 'online_lobby');
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await shot(tester, 'online_lobby_2');
  });

  testWidgets('online game', (tester) async {
    final api = onlineWorld();
    await pumpApp(tester, online: api);
    await tester.tap(find.text('Play Online'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('vs bobby'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final id = api.games.values.firstWhere((g) => g.black == 'bob').id;
    api.opponentReacts(id, 'Good luck!');
    api.updateGame(id, (g) => g.copyWith(drawOfferBy: 'bob'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shot(tester, 'online_game', settle: false);
  });

  testWidgets('home', (tester) async {
    await pumpApp(tester);
    await shot(tester, 'home');
  });

  testWidgets('settings', (tester) async {
    final settings = AppSettings();
    await pumpApp(tester, settings: settings);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await shot(tester, 'settings');
    settings
      ..boardTheme = BoardTheme.midnight
      ..pieceStyle = PieceStyle.gold;
    await shot(tester, 'settings_midnight_gold');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pass & Play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start game'));
    await tester.pumpAndSettle();
    for (final m in ['e2e4', 'e7e5', 'g1f3', 'b8c6']) {
      await moveOnBoard(tester, m);
    }
    await shot(tester, 'pass_and_play_midnight_gold');
  });

  testWidgets('timed game vs bot', (tester) async {
    final settings = AppSettings()..botClock = const TimeControl(5);
    await pumpApp(tester, settings: settings);
    await tester.tap(find.text('Play vs Computer'));
    await tester.pumpAndSettle();
    await shot(tester, 'bot_select_clock');
    await tester.tap(find.text('Play Atlas'));
    await tester.pumpAndSettle();
    await moveOnBoard(tester, 'e2e4');
    await waitUntil(tester, () => find.text('Thinking…').evaluate().isEmpty);
    await tester.pump(const Duration(seconds: 7));
    await shot(tester, 'vs_bot_clock');
  });

  testWidgets('coach', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Play vs Computer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pip'));
    await tester.pump();
    await tester.tap(find.text('Play Pip'));
    await tester.pumpAndSettle();
    await moveOnBoard(tester, 'f2f3');
    await waitUntil(tester, () => find.text('Try again').evaluate().isNotEmpty);
    await waitUntil(tester, () => find.text('Thinking…').evaluate().isEmpty);
    await shot(tester, 'coach_bubble');
  });

  testWidgets('reactions', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Play vs Computer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Viktor'));
    await tester.pump();
    await tester.tap(find.text('Play Viktor'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.tap(find.byTooltip('React'));
    await tester.pumpAndSettle();
    await shot(tester, 'reaction_picker');
    await tester.tap(find.text('Nice move!'));
    await tester.pump(const Duration(milliseconds: 400));
    await shot(tester, 'reactions');
  });

  testWidgets('review', (tester) async {
    tester.view.physicalSize = const Size(412, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final record = GameRecord(
      id: 'shot',
      playedAt: DateTime(2026, 11, 24),
      startFen: ChessGame().startFen,
      moves: const ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'g8f6', 'f3g5', 'd7d5', 'e4d5',
        'f6d5', 'g5f7', 'e8f7', 'd1f3', 'f7e6', 'b1c3', 'c6b4', 'f3e4', 'c7c6', 'a2a3', 'b4a6',
        'd2d4', 'a6c7', 'c4d5', 'c6d5', 'e4e5', 'e6d7', 'c3d5'],
      white: 'You',
      black: 'Rosa',
      winner: Side.white,
      reason: EndReason.resignation,
      you: Side.white,
    );
    await tester.pumpWidget(RepaintBoundary(
      key: _rootKey,
      child: SettingsScope(
        settings: AppSettings(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: ReviewScreen(record: record),
        ),
      ),
    ));
    for (var i = 0; i < 6 && find.text('accuracy').evaluate().isEmpty; i++) {
      await waitUntil(tester, () => find.text('accuracy').evaluate().isNotEmpty);
    }
    await shot(tester, 'review');
  });

  testWidgets('train', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    await shot(tester, 'train');
    await tester.tap(find.text('Openings'));
    await tester.pumpAndSettle();
    await shot(tester, 'openings');
    await tester.scrollUntilVisible(find.text('Sicilian Najdorf'), 300);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sicilian Najdorf'));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    await shot(tester, 'opening_trainer');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Puzzles'));
    await tester.pump(const Duration(milliseconds: 400));
    await waitUntil(tester, () => find.textContaining('Your move as').evaluate().isNotEmpty);
    await shot(tester, 'puzzle');
  });

  testWidgets('pass and play setup', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Pass & Play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3 | 2'));
    await shot(tester, 'pass_and_play_setup');
  });

  testWidgets('pass and play', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Pass & Play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start game'));
    await tester.pumpAndSettle();
    // A short game: 1.e4 e5 2.Qh5 Nc6 3.Bc4 Nf6 4.Qxf7# (scholar's mate)
    for (final m in ['e2e4', 'e7e5', 'd1h5', 'b8c6', 'f1c4', 'g8f6']) {
      await moveOnBoard(tester, m);
    }
    await tester.tapAt(squareCentre(tester, 'h5'));
    await tester.pump();
    await shot(tester, 'pass_and_play_selected', settle: false);
    await tester.tapAt(squareCentre(tester, 'f7'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shot(tester, 'pass_and_play_mate', settle: false);
  });

  testWidgets('vs computer', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Play vs Computer'));
    await tester.pumpAndSettle();
    await shot(tester, 'bot_select');

    await tester.tap(find.text('Play Atlas'));
    await tester.pumpAndSettle();
    for (final m in ['e2e4', 'g1f3', 'f1c4']) {
      await moveOnBoard(tester, m);
      await waitUntil(tester, () => find.text('Thinking…').evaluate().isEmpty);
    }
    await tester.tap(find.text('Hint'));
    await tester.pump();
    await waitUntil(tester, () => find.text('Hint').evaluate().isNotEmpty);
    await shot(tester, 'vs_bot_hint');
  });
}

/// Pumps until [done], letting real background work (the engine) run.
Future<void> waitUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 300));
    if (done()) break;
  }
}

Offset squareCentre(WidgetTester tester, String square) {
  final board = find.byType(ChessBoard);
  final topLeft = tester.getTopLeft(board);
  final sq = tester.getSize(board).width / 8;
  final file = ChessGame.files.indexOf(square[0]);
  final rank = int.parse(square[1]);
  return topLeft + Offset(file * sq + sq / 2, (8 - rank) * sq + sq / 2);
}

Future<void> moveOnBoard(WidgetTester tester, String move) async {
  await tester.tapAt(squareCentre(tester, move.substring(0, 2)));
  await tester.pump();
  await tester.tapAt(squareCentre(tester, move.substring(2, 4)));
  await tester.pump(const Duration(milliseconds: 300));
}

/// Reads assets straight from the project folder (for the board textures).
class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(await File(key).readAsBytes());
}
