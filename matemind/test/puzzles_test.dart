import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/board/chess_board.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/puzzles/puzzles.dart';
import 'package:matemind/screens/puzzles_screen.dart';
import 'package:matemind/settings/settings.dart';

const _mateIn1 =
    '1TQwJ,1r3R1k/p2q3p/1p1p2p1/2p1b3/4P3/1BP5/PP3QPP/R5K1 b - - 0 26,b8f8 f2f8,400,mateIn1';

void main() {
  test('every bundled puzzle is legal and ends the way it says', () {
    final lines = File('assets/puzzles/puzzles.csv').readAsLinesSync();
    expect(lines.length, greaterThan(3000));
    for (final line in lines) {
      final p = Puzzle.parse(line)!;
      final g = ChessGame(fen: p.fen);
      for (final m in p.moves) {
        expect(g.playUci(m), isTrue, reason: '${p.id}: $m');
      }
      if (p.themes.contains('mateIn1') || p.themes.contains('mateIn2')) {
        expect(g.outcome?.reason, EndReason.checkmate, reason: p.id);
      }
    }
  });

  test('ratings go up for a solve and down for a miss', () {
    expect(newPuzzleRating(player: 1000, puzzle: 1000, solved: true, played: 50), 1010);
    expect(newPuzzleRating(player: 1000, puzzle: 1000, solved: false, played: 50), 990);
    // Beating a much harder puzzle is worth more.
    expect(newPuzzleRating(player: 1000, puzzle: 1400, solved: true, played: 50), greaterThan(1015));
    expect(themeLabel('hangingPiece'), 'Hanging piece');
    expect(themeLabel('mateIn2'), 'Mate in 2');
  });

  test('the next puzzle is near your rating and not one you just did', () {
    final bank = PuzzleBank([
      for (final (id, r) in [('a', 800), ('b', 1000), ('c', 1050), ('d', 1600)])
        Puzzle(id: id, fen: '', moves: const [], rating: r, themes: const []),
    ]);
    final picked = {for (var i = 0; i < 20; i++) bank.next(1000, {'b'}, Random(i)).id};
    expect(picked, {'c'});
  });

  testWidgets('solving a puzzle raises your rating', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = AppSettings();
    await tester.pumpWidget(SettingsScope(
      settings: settings,
      child: MaterialApp(home: PuzzlesScreen(bank: PuzzleBank([Puzzle.parse(_mateIn1)!]))),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.text('Watch the last move…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('Your move as White'), findsOneWidget);

    final board = find.byType(ChessBoard);
    final sq = tester.getSize(board).width / 8;
    Offset at(String s) => tester.getTopLeft(board) +
        Offset(('abcdefgh'.indexOf(s[0]) + 0.5) * sq, (8 - int.parse(s[1]) + 0.5) * sq);
    await tester.tapAt(at('f2'));
    await tester.pump();
    await tester.tapAt(at('f8'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Solved!'), findsOneWidget);
    expect(settings.puzzleRating, greaterThan(1000));
    expect(settings.puzzleStreak, 1);
  });
}
