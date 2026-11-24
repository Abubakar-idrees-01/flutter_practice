import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/board/chess_board.dart';
import 'package:matemind/game/chess_clock.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/main.dart';
import 'package:matemind/online/online_models.dart';
import 'package:matemind/screens/widgets/move_list.dart';
import 'package:matemind/settings/settings.dart';

import 'fakes/fake_online_api.dart';

Offset squareCentre(
  WidgetTester tester,
  String square, {
  bool flipped = false,
}) {
  final board = find.byType(ChessBoard);
  final topLeft = tester.getTopLeft(board);
  final sq = tester.getSize(board).width / 8;
  final file = 'abcdefgh'.indexOf(square[0]);
  final rank = int.parse(square[1]);
  final col = flipped ? 7 - file : file;
  final row = flipped ? rank - 1 : 8 - rank;
  return topLeft + Offset(col * sq + sq / 2, row * sq + sq / 2);
}

/// Lets a second of animations run (pumpAndSettle never ends while a
/// spinner or a running clock is on screen).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late FakeOnlineApi api;
  late AppSettings settings;

  setUp(() {
    api = FakeOnlineApi(signedInAs: 'me');
    api.addPlayer('me', 'anna', rating: 1250);
    api.addPlayer('bob', 'bobby', rating: 1300);
    api.friends.add(
      const Friendship(requester: 'me', addressee: 'bob', accepted: true),
    );
    settings = AppSettings();
  });

  Future<void> openOnline(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MateMindApp(settings: settings, online: api));
    await tester.tap(find.text('Play Online'));
    await tester.pumpAndSettle();
  }

  int moveCount(WidgetTester tester) => find
      .descendant(
        of: find.byType(MoveList),
        matching: find.byType(GestureDetector),
      )
      .evaluate()
      .length;

  testWidgets('create an account, then see the lobby', (tester) async {
    api = FakeOnlineApi();
    api.addPlayer('bob', 'bobby');
    await openOnline(tester);
    expect(find.text('Play friends anywhere'), findsOneWidget);

    // A taken username is caught before signing up.
    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'Bobby');
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'anna@mail.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'secret1',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('is taken'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'anna');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('anna'), findsOneWidget);
    expect(find.text('1200'), findsOneWidget);
    expect(find.text('Add your first friend'), findsOneWidget);
  });

  testWidgets('add a friend by username', (tester) async {
    api.friends.clear();
    await openOnline(tester);
    await tester.tap(find.text('Add your first friend'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'BOBBY');
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();
    expect(find.text('Friend request sent to BOBBY.'), findsOneWidget);
    expect(find.text('Friend request sent'), findsOneWidget); // in the list
  });

  testWidgets('challenge a friend: the game waits, then starts', (
    tester,
  ) async {
    settings.onlineClock = const TimeControl(10);
    await openOnline(tester);
    expect(find.text('bobby'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Challenge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('White'));
    await tester.tap(find.text('Send challenge'));
    await settle(tester);
    expect(api.calls, contains('challenge bob white 10+0'));
    expect(find.text('Waiting for bobby…'), findsOneWidget);

    // Bob accepts on his phone.
    final id = api.games.keys.single;
    api.updateGame(id, (g) => g.copyWith(status: OnlineStatus.active));
    await settle(tester);
    expect(find.text('You play White: make the first move.'), findsOneWidget);
    expect(find.text('10:00'), findsNWidgets(2));
  });

  testWidgets('a live game: moves both ways, reactions, draw offer', (
    tester,
  ) async {
    final id = api.addGame(white: 'me', black: 'bob');
    await openOnline(tester);
    expect(find.text('Your move'), findsOneWidget);
    await tester.tap(find.text('vs bobby'));
    await tester.pumpAndSettle();

    await tester.tapAt(squareCentre(tester, 'e2'));
    await tester.pump();
    await tester.tapAt(squareCentre(tester, 'e4'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('move e2e4 0'));
    expect(api.games[id]!.moves, ['e2e4']);

    // Bob answers and sends a reaction.
    api.opponentMoves(id, 'c7c5');
    api.opponentReacts(id, '🔥');
    await tester.pumpAndSettle();
    expect(moveCount(tester), 2);
    expect(find.text('🔥'), findsOneWidget);

    // Bob offers a draw; it is accepted.
    api.updateGame(id, (g) => g.copyWith(drawOfferBy: 'bob'));
    await tester.pumpAndSettle();
    expect(find.text('bobby offers a draw'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Accept'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('answerDraw true'));
    expect(find.text('Draw'), findsWidgets);
    expect(find.text('Draw agreed'), findsOneWidget);

    // It was saved for review.
    expect(settings.history.games.single.id, 'online-$id');
    expect(settings.history.games.single.you, Side.white);
  });

  testWidgets('the coach is off online and only your side can move', (
    tester,
  ) async {
    settings.coachTips = true;
    final id = api.addGame(white: 'bob', black: 'me');
    await openOnline(tester);
    await tester.tap(find.text('vs bobby'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Coach tips'), findsNothing);
    expect(find.text('bobby plays White and moves first.'), findsOneWidget);

    // Black's board is turned round; it is not your move yet.
    await tester.tapAt(squareCentre(tester, 'e2', flipped: true));
    await tester.pump();
    await tester.tapAt(squareCentre(tester, 'e4', flipped: true));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('move')), isEmpty);

    api.opponentMoves(id, 'd2d4');
    await tester.pumpAndSettle();
    await tester.tapAt(squareCentre(tester, 'd7', flipped: true));
    await tester.pump();
    await tester.tapAt(squareCentre(tester, 'd5', flipped: true));
    await tester.pumpAndSettle();
    expect(api.games[id]!.moves, ['d2d4', 'd7d5']);
    expect(find.text('Coach'), findsNothing);
  });

  testWidgets('a refused move is taken back to the server position', (
    tester,
  ) async {
    final id = api.addGame(white: 'me', black: 'bob');
    await openOnline(tester);
    await tester.tap(find.text('vs bobby'));
    await tester.pumpAndSettle();

    api.nextMoveAnswer = 'stale';
    await tester.tapAt(squareCentre(tester, 'g1'));
    await tester.pump();
    await tester.tapAt(squareCentre(tester, 'f3'));
    await tester.pumpAndSettle();
    expect(moveCount(tester), 0);
    expect(
      find.text('The game moved on. Here is the latest position.'),
      findsOneWidget,
    );
    expect(api.games[id]!.moves, isEmpty);
  });

  testWidgets('resign: confirm, then the result with the rating change', (
    tester,
  ) async {
    final id = api.addGame(white: 'me', black: 'bob');
    api.opponentMoves(id, 'e2e4'); // the fake lets the test play White's move
    api.opponentMoves(id, 'e7e5');
    await openOnline(tester);
    await tester.tap(find.text('vs bobby'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resign'));
    await tester.pumpAndSettle();
    expect(find.text('Resign?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Resign'));
    await tester.pumpAndSettle();
    expect(find.text('bobby wins'), findsOneWidget);
    expect(find.text('Rating 1242  (-8)'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Rematch'));
    await settle(tester);
    expect(api.calls, contains('challenge bob black null'));
    expect(find.text('Waiting for bobby…'), findsOneWidget);
  });

  testWidgets('before both have moved you can abort instead', (tester) async {
    final id = api.addGame(white: 'me', black: 'bob');
    await openOnline(tester);
    await tester.tap(find.text('vs bobby'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abort'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Abort'));
    await tester.pumpAndSettle();
    expect(api.games[id]!.status, OnlineStatus.aborted);
    expect(find.text('Game called off'), findsOneWidget);
  });

  testWidgets('an incoming challenge can be accepted from the lobby', (
    tester,
  ) async {
    api.addGame(
      white: 'bob',
      black: 'me',
      createdBy: 'bob',
      status: OnlineStatus.invited,
      control: const TimeControl(3, 2),
    );
    await openOnline(tester);
    expect(find.text('bobby challenges you'), findsOneWidget);
    expect(find.text('3 | 2 · you play Black'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Play'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('answerChallenge true'));
    expect(find.text('vs bobby'), findsOneWidget); // the game screen title
  });

  testWidgets('when your clock runs out the server is asked to confirm', (
    tester,
  ) async {
    final id = api.addGame(
      white: 'me',
      black: 'bob',
      control: const TimeControl(1),
    );
    api.opponentMoves(id, 'e2e4');
    api.opponentMoves(id, 'e7e5');
    api.timeoutAnswer = 60000; // the opening sync: a full minute left
    await openOnline(tester);
    await tester.tap(find.text('vs bobby'));
    await settle(tester);
    expect(find.text('1:00'), findsOneWidget); // Bob's clock waits
    expect(find.text('0:59'), findsOneWidget); // yours runs

    api.calls.clear();
    api.timeoutAnswer = 0;
    await tester.pump(const Duration(seconds: 61));
    await tester.pump();
    expect(api.calls, contains('claimTimeout'));
    await settle(tester);
    expect(api.games[id]!.result, '0-1');
    expect(find.text('Time out'), findsOneWidget);
  });
}
