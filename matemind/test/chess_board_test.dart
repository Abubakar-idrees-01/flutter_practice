import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/board/chess_board.dart';
import 'package:matemind/game/chess_game.dart';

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

Future<void> pumpBoard(WidgetTester tester, ChessGame game,
    {bool flipped = false, Side? playableSide}) {
  return tester.pumpWidget(MaterialApp(
    home: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: _boardSize,
        child: ChessBoard(game: game, flipped: flipped, playableSide: playableSide),
      ),
    ),
  ));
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

  testWidgets('illegal tap does nothing; flipped board maps squares', (tester) async {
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
    final choices = find.descendant(of: find.byType(AlertDialog), matching: find.byType(InkWell));
    await tester.tap(choices.at(1));
    await tester.pumpAndSettle();
    expect(game.pieceAt('b8')?.kind, PieceKind.rook);
  });
}
