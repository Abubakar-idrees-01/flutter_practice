import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/board/chess_board.dart';
import 'package:matemind/main.dart';
import 'package:matemind/screens/widgets/move_list.dart';
import 'package:matemind/screens/widgets/player_bar.dart';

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

/// Lets the bot's background thinking (real time) and its short "human"
/// pause (test time) both finish.
Future<void> waitForBot(WidgetTester tester, bool Function() done) async {
  for (var k = 0; k < 40 && !done(); k++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  Future<void> openBots(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MateMindApp());
    await tester.tap(find.text('Play vs Computer'));
    await tester.pumpAndSettle();
  }

  testWidgets('the bot answers your move, and undo takes both back', (
    tester,
  ) async {
    await openBots(tester);
    await tester.tap(find.text('Pip'));
    await tester.pump();
    await tester.tap(find.text('Play Pip'));
    await tester.pumpAndSettle();
    expect(find.text('vs Pip'), findsOneWidget);

    await tester.tapAt(squareCentre(tester, 'e2'));
    await tester.pump();
    await tester.tapAt(squareCentre(tester, 'e4'));
    await tester.pump();

    // The move list shows e4 and the bot's reply (each move is tappable).
    final moveItems = find.descendant(
      of: find.byType(MoveList),
      matching: find.byType(GestureDetector),
    );
    await waitForBot(tester, () => moveItems.evaluate().length >= 2);
    expect(moveItems, findsNWidgets(2));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Make the first move'), findsOneWidget);
  });

  testWidgets('playing black: the bot opens the game', (tester) async {
    await openBots(tester);
    await tester.tap(find.text('Black'));
    await tester.pump();
    await tester.tap(find.text('Play Atlas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final firstMove = find.text('1.');
    await waitForBot(tester, () => firstMove.evaluate().isNotEmpty);
    expect(firstMove, findsOneWidget);
  });

  testWidgets('the coach comments on your move and lets you try again', (
    tester,
  ) async {
    await openBots(tester);
    await tester.tap(find.text('Pip'));
    await tester.pump();
    await tester.tap(find.text('Play Pip'));
    await tester.pumpAndSettle();

    // 1.f3 is a poor first move.
    await tester.tapAt(squareCentre(tester, 'f2'));
    await tester.pump();
    await tester.tapAt(squareCentre(tester, 'f3'));
    await tester.pump();
    final verdict = find.textContaining(
      RegExp('Inaccuracy|Mistake|Good|Excellent|Best'),
    );
    await waitForBot(tester, () => find.text('Try again').evaluate().isNotEmpty);
    expect(verdict, findsWidgets);
    expect(find.text('Try again'), findsOneWidget);

    // Wait for Pip's reply so the screen is calm.
    await waitForBot(tester, () => find.byType(ThinkingDots).evaluate().isEmpty);
    await tester.pump(
      const Duration(milliseconds: 500),
    ); // let the bubble open fully
    await tester.tap(find.text('Show me'));
    await tester.pumpAndSettle();
    expect(find.text('Make the first move'), findsOneWidget);
  });

  testWidgets('the bot greets you, and you can send a reaction', (tester) async {
    await openBots(tester);
    await tester.tap(find.text('Rosa'));
    await tester.pump();
    await tester.tap(find.text('Play Rosa'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 700));
    // Rosa says one of her greetings.
    expect(find.textContaining(RegExp("Let's have fun|Ready when you are")), findsOneWidget);

    await tester.tap(find.byTooltip('React'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Good luck!'));
    await tester.pumpAndSettle(); // the sheet closes
    expect(find.text('Good luck!'), findsOneWidget); // in your speech bubble
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 500)); // fade-out
    expect(find.text('Good luck!'), findsNothing); // bubbles fade away
  });
}
