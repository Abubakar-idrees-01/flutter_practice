import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/game/chess_game.dart';

void play(ChessGame game, List<String> moves) {
  for (final m in moves) {
    final ok = game.move(m.substring(0, 2), m.substring(2, 4));
    expect(ok, isTrue, reason: 'move $m should be legal');
  }
}

void main() {
  test('starts with white to move and 20 legal first moves', () {
    final game = ChessGame();
    expect(game.turn, Side.white);
    var count = 0;
    for (final f in ChessGame.files.split('')) {
      count += game.legalTargets('${f}2').length + game.legalTargets('${f}1').length;
    }
    expect(count, 20);
  });

  test('rejects illegal moves and moving out of turn', () {
    final game = ChessGame();
    expect(game.move('e2', 'e5'), isFalse);
    expect(game.move('e7', 'e5'), isFalse);
    expect(game.moves, isEmpty);
  });

  test("fool's mate is checkmate for black", () {
    final game = ChessGame();
    play(game, ['f2f3', 'e7e5', 'g2g4', 'd8h4']);
    expect(game.outcome?.reason, EndReason.checkmate);
    expect(game.outcome?.winner, Side.black);
    expect(game.moves.last.san, 'Qh4#');
    expect(game.legalTargets('a2'), isEmpty);
  });

  test('check is reported with the king square', () {
    final game = ChessGame();
    play(game, ['e2e4', 'f7f6', 'd1h5']);
    expect(game.inCheck, isTrue);
    expect(game.checkedKingSquare, 'e8');
  });

  test('stalemate is a draw', () {
    final game = ChessGame(fen: '7k/5Q2/6K1/8/8/8/8/8 w - - 0 1');
    play(game, ['f7f8']); // not stalemate: Qf8 is check
    game.undo();
    play(game, ['g6h6']); // black king has no moves and is not in check
    expect(game.outcome?.reason, EndReason.stalemate);
    expect(game.outcome?.isDraw, isTrue);
  });

  test('castling, en passant and promotion all work', () {
    final castle = ChessGame(fen: 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1');
    play(castle, ['e1g1']);
    expect(castle.moves.last.san, 'O-O');
    expect(castle.pieceAt('f1')?.kind, PieceKind.rook);

    final ep = ChessGame(fen: '4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1');
    play(ep, ['e5d6']);
    expect(ep.pieceAt('d5'), isNull);
    expect(ep.moves.last.captured, PieceKind.pawn);

    final promo = ChessGame(fen: '4k3/1P6/8/8/8/8/8/4K3 w - - 0 1');
    expect(promo.isPromotion('b7', 'b8'), isTrue);
    expect(promo.move('b7', 'b8', promotion: PieceKind.knight), isTrue);
    expect(promo.pieceAt('b8')?.kind, PieceKind.knight);
  });

  test('threefold repetition is a draw', () {
    final game = ChessGame();
    play(game, ['g1f3', 'g8f6', 'f3g1', 'f6g8', 'g1f3', 'g8f6', 'f3g1', 'f6g8']);
    expect(game.outcome?.reason, EndReason.threefoldRepetition);
  });

  test('king against king is insufficient material', () {
    final game = ChessGame(fen: '4k3/8/8/8/8/8/3q4/4K3 w - - 0 1');
    play(game, ['e1d2']);
    expect(game.outcome?.reason, EndReason.insufficientMaterial);
  });

  test('fifty moves without capture or pawn move is a draw', () {
    final game = ChessGame(fen: '4k3/8/8/8/8/8/8/R3K3 w - - 99 80');
    play(game, ['a1a2']);
    expect(game.outcome?.reason, EndReason.fiftyMoveRule);
  });

  test('engine notation round-trips, including promotion', () {
    final game = ChessGame(fen: '4k3/1P6/8/8/8/8/8/4K3 w - - 0 1');
    expect(game.playUci('b7b8r'), isTrue);
    expect(game.pieceAt('b8')?.kind, PieceKind.rook);
    expect(game.uciMoves, ['b7b8r']);
    game.newGame();
    expect(game.fen, '4k3/1P6/8/8/8/8/8/4K3 w - - 0 1');
  });

  test('undo, resign, draw and captured material', () {
    final game = ChessGame();
    play(game, ['e2e4', 'd7d5', 'e4d5']);
    expect(game.capturedBy(Side.white), [PieceKind.pawn]);
    expect(game.materialLead(Side.white), 1);

    game.undo();
    expect(game.pieceAt('d5')?.side, Side.black);
    expect(game.turn, Side.white);

    game.resign(Side.white);
    expect(game.outcome?.winner, Side.black);
    expect(game.canUndo, isFalse);
    expect(game.move('e4', 'd5'), isFalse);

    game.newGame();
    expect(game.moves, isEmpty);
    game.agreeDraw();
    expect(game.outcome?.isDraw, isTrue);
  });
}
