import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/ui/kit.dart';
import 'package:matemind/board/chess_board.dart';
import 'package:matemind/main.dart';
import 'package:matemind/settings/settings.dart';

void main() {
  Future<void> openPassAndPlay(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MateMindApp());
    await tester.tap(find.text('Pass & Play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No clock'));
    await tester.tap(find.text('Start game'));
    await tester.pumpAndSettle();
  }

  testWidgets('resigning shows the result and rematch starts again', (
    tester,
  ) async {
    await openPassAndPlay(tester);
    expect(find.text('Make the first move'), findsOneWidget);

    await tester.tap(find.text('Resign'));
    await tester.pumpAndSettle();
    expect(find.text('White resigns?'), findsOneWidget);
    await tester.tap(find.widgetWithText(GameButton, 'Resign'));
    await tester.pumpAndSettle();

    expect(find.text('Black wins'), findsOneWidget);
    expect(find.text('Resignation'), findsOneWidget);
    await tester.tap(find.text('Rematch'));
    await tester.pumpAndSettle();
    expect(find.text('Black wins'), findsNothing);
    expect(find.text('Make the first move'), findsOneWidget);
  });

  testWidgets('agreed draw ends the game', (tester) async {
    await openPassAndPlay(tester);
    await tester.tap(find.text('Draw'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(GameButton, 'Draw'));
    await tester.pumpAndSettle();
    expect(find.text('Draw agreed'), findsOneWidget);
  });

  testWidgets('a timed game: the clock runs and a flag ends the game', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The coach thinks on a real background thread, which fake time can't
    // wait for, so it is off here.
    await tester.pumpWidget(MateMindApp(settings: AppSettings()..coachTips = false));
    await tester.tap(find.text('Pass & Play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 min'));
    await tester.tap(find.text('Start game'));
    await tester.pumpAndSettle();

    // Both clocks show 1:00 and nothing runs before White's first move.
    expect(find.text('1:00'), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('1:00'), findsNWidgets(2));

    final board = find.byType(ChessBoard);
    final sq = tester.getSize(board).width / 8;
    Offset at(int col, int row) =>
        tester.getTopLeft(board) + Offset(col * sq + sq / 2, row * sq + sq / 2);
    await tester.tapAt(at(4, 6)); // e2
    await tester.pump();
    await tester.tapAt(at(4, 4)); // e4
    await tester.pump(const Duration(milliseconds: 300));

    // Now Black's clock runs.
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('0:49'), findsOneWidget); // 10.3 s used
    expect(find.text('1:00'), findsOneWidget);

    // Black lets the time run out.
    await tester.pump(const Duration(seconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('White wins'), findsOneWidget);
    expect(find.text('Time out'), findsOneWidget);
  });
}
