import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/board/chess_board.dart';
import 'package:matemind/ui/kit.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/settings/settings.dart';

const _boardSize = 400.0;
const _sq = _boardSize / 8;

/// Centre of [square] in global coordinates (board at the top-left).
Offset centre(String square, {bool flipped = false}) {
  final file = ChessGame.files.indexOf(square[0]);
  final rank = int.parse(square[1]);
  final col = flipped ? 7 - file : file;
  final row = flipped ? rank - 1 : 8 - rank;
  return Offset(col * _sq + _sq / 2, row * _sq + _sq / 2);
}

Future<void> pumpBoard(
  WidgetTester tester,
  ChessGame game, {
  bool flipped = false,
  Side? playableSide,
  AppSettings? settings,
}) {
  return tester.pumpWidget(
    SettingsScope(
      settings: settings ?? AppSettings(),
      child: MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: _boardSize,
            child: ChessBoard(
              game: game,
              flipped: flipped,
              playableSide: playableSide,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('tap a piece then a square to move', (tester) async {
    final game = ChessGame();
    await pumpBoard(tester, game);
    await tester.tapAt(centre('e2'));
    await tester.pump();
    await tester.tapAt(centre('e4'));
    await tester.pump();
    expect(game.moves.single.san, 'e4');
  });

  testWidgets('drag a piece to move', (tester) async {
    final game = ChessGame();
    await pumpBoard(tester, game);
    await tester.dragFrom(centre('g1'), centre('f3') - centre('g1'));
    await tester.pump();
    expect(game.moves.single.san, 'Nf3');
  });

  testWidgets('illegal tap does nothing; flipped board maps squares', (
    tester,
  ) async {
    final game = ChessGame();
    await pumpBoard(tester, game, flipped: true);
    await tester.tapAt(centre('e2', flipped: true));
    await tester.pump();
    await tester.tapAt(centre('e5', flipped: true));
    await tester.pump();
    expect(game.moves, isEmpty);
    // The illegal tap cleared the selection, so pick the pawn again.
    await tester.tapAt(centre('e2', flipped: true));
    await tester.pump();
    await tester.tapAt(centre('e4', flipped: true));
    await tester.pump();
    expect(game.moves.single.san, 'e4');
  });

  testWidgets('playableSide blocks the other side', (tester) async {
    final game = ChessGame();
    await pumpBoard(tester, game, playableSide: Side.black);
    await tester.tapAt(centre('e2'));
    await tester.pump();
    await tester.tapAt(centre('e4'));
    await tester.pump();
    expect(game.moves, isEmpty);
  });

  testWidgets('promotion asks which piece', (tester) async {
    final game = ChessGame(fen: '4k3/1P6/8/8/8/8/8/4K3 w - - 0 1');
    await pumpBoard(tester, game);
    await tester.tapAt(centre('b7'));
    await tester.pump();
    await tester.tapAt(centre('b8'));
    await tester.pumpAndSettle();
    expect(find.text('Promote pawn to'), findsOneWidget);
    // Choices are queen, rook, bishop, knight — pick the rook.
    final choices = find.descendant(
      of: find.byType(GameDialog),
      matching: find.byType(Pressable),
    );
    await tester.tap(choices.at(1));
    await tester.pumpAndSettle();
    expect(game.pieceAt('b8')?.kind, PieceKind.rook);
  });

  testWidgets('with "always queen" on, promotion skips the question', (
    tester,
  ) async {
    final game = ChessGame(fen: '4k3/1P6/8/8/8/8/8/4K3 w - - 0 1');
    await pumpBoard(tester, game, settings: AppSettings()..autoQueen = true);
    await tester.tapAt(centre('b7'));
    await tester.pump();
    await tester.tapAt(centre('b8'));
    await tester.pumpAndSettle();
    expect(find.text('Promote pawn to'), findsNothing);
    expect(game.pieceAt('b8')?.kind, PieceKind.queen);
  });

  group('slide animation diff', () {
    Map<String, BoardPiece> snap(ChessGame g) => {
      for (final r in '12345678'.split(''))
        for (final f in ChessGame.files.split('')) '$f$r': ?g.pieceAt('$f$r'),
    };

    test('castling slides both king and rook', () {
      final g = ChessGame(fen: 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1');
      final before = snap(g);
      g.move('e1', 'g1');
      final (slides, fades) = diffBoards(before, snap(g));
      expect(slides, {'g1': 'e1', 'f1': 'h1'});
      expect(fades, isEmpty);
    });

    test('a capture slides the attacker and fades the victim', () {
      final g = ChessGame(fen: '4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1');
      final before = snap(g);
      g.move('e4', 'd5');
      final (slides, fades) = diffBoards(before, snap(g));
      expect(slides, {'d5': 'e4'});
      expect(fades.keys, ['d5']);
      expect(fades['d5']!.side, Side.black);
    });

    test('en passant fades the pawn beside, and undo slides back', () {
      final g = ChessGame(fen: '4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1');
      final before = snap(g);
      g.move('e5', 'd6');
      final (slides, fades) = diffBoards(before, snap(g));
      expect(slides, {'d6': 'e5'});
      expect(fades.keys, ['d5']);

      final after = snap(g);
      g.undo();
      final (back, _) = diffBoards(after, snap(g));
      expect(back, {'e5': 'd6'});
    });

    test('promotion slides the pawn up as the new piece', () {
      final g = ChessGame(fen: '4k3/1P6/8/8/8/8/8/4K3 w - - 0 1');
      final before = snap(g);
      g.move('b7', 'b8', promotion: PieceKind.knight);
      final (slides, _) = diffBoards(before, snap(g));
      expect(slides, {'b8': 'b7'});
    });

    test('a new game does not animate', () {
      final g = ChessGame();
      for (final m in ['e2e4', 'e7e5', 'g1f3', 'b8c6']) {
        g.playUci(m);
      }
      final before = snap(g);
      g.newGame();
      final (slides, fades) = diffBoards(before, snap(g));
      expect(slides, isEmpty);
      expect(fades, isEmpty);
    });
  });
}
