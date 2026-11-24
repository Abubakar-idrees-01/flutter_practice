import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/board/chess_board.dart';
import 'package:matemind/openings/openings.dart';
import 'package:matemind/screens/opening_trainer_screen.dart';
import 'package:matemind/settings/settings.dart';

void main() {
  testWidgets('a wrong move is taken back; the line can be completed', (tester) async {
    tester.view.physicalSize = const Size(412, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = AppSettings();
    final italian = openings.firstWhere((o) => o.name == 'Italian Game');
    await tester.pumpWidget(SettingsScope(
      settings: settings,
      child: MaterialApp(home: OpeningTrainerScreen(opening: italian)),
    ));
    await tester.pumpAndSettle();

    final board = find.byType(ChessBoard);
    final sq = tester.getSize(board).width / 8;
    Offset at(String s) => tester.getTopLeft(board) +
        Offset(('abcdefgh'.indexOf(s[0]) + 0.5) * sq, (8 - int.parse(s[1]) + 0.5) * sq);
    Future<void> play(String uci) async {
      await tester.tapAt(at(uci.substring(0, 2)));
      await tester.pump();
      await tester.tapAt(at(uci.substring(2, 4)));
      await tester.pump();
    }

    await play('d2d4'); // not the Italian
    expect(find.text('That is not the book move.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Not quite. Try another move.'), findsOneWidget);

    for (var i = 0; i < italian.moves.length; i += 2) {
      await play(italian.moves[i]);
      await tester.pump(const Duration(milliseconds: 700)); // the reply
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('Line complete!'), findsOneWidget);
    expect(settings.learnedOpenings, contains('Italian Game'));
  });
}
