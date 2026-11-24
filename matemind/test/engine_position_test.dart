import 'dart:math';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/engine/position.dart';

void main() {
  // Standard perft numbers from the chess programming community: if move
  // generation has any bug (castling, en passant, promotion, pins, checks),
  // these counts come out wrong.
  group('perft', () {
    test('start position', () {
      final p = Position();
      expect(p.perft(1), 20);
      expect(p.perft(2), 400);
      expect(p.perft(3), 8902);
      expect(p.perft(4), 197281);
    });

    test('"Kiwipete" — castling, pins, en passant, promotions', () {
      final p = Position('r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1');
      expect(p.perft(1), 48);
      expect(p.perft(2), 2039);
      expect(p.perft(3), 97862);
    });

    test('position 3 — en passant and rook endings', () {
      final p = Position('8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1');
      expect(p.perft(1), 14);
      expect(p.perft(2), 191);
      expect(p.perft(3), 2812);
      expect(p.perft(4), 43238);
    });

    test('position 4 — promotions and castling under attack', () {
      final p = Position('r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1');
      expect(p.perft(1), 6);
      expect(p.perft(2), 264);
      expect(p.perft(3), 9467);
    });

    test('position 5', () {
      final p = Position('rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8');
      expect(p.perft(1), 44);
      expect(p.perft(2), 1486);
      expect(p.perft(3), 62379);
    });
  });

  test('make + unmake restores the position and its hash', () {
    final p = Position('r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1');
    final board = List.of(p.board);
    final hash = p.hash;
    for (final m in p.legalMoves()) {
      p.makeMove(m);
      p.unmakeMove();
      expect(p.board, board, reason: moveToUci(m));
      expect(p.hash, hash, reason: moveToUci(m));
    }
  });

  test('same position reached two ways has the same hash', () {
    final a = Position()..playUci('g1f3')..playUci('g8f6')..playUci('b1c3');
    final b = Position()..playUci('b1c3')..playUci('g8f6')..playUci('g1f3');
    expect(a.hash, b.hash);
  });

  test('legal moves match the chess package over random games', () {
    final random = Random(7);
    for (var game = 0; game < 30; game++) {
      final ours = Position();
      final theirs = ch.Chess();
      for (var ply = 0; ply < 80 && !theirs.game_over; ply++) {
        final expected = theirs
            .generate_moves()
            .map((m) =>
                '${m.fromAlgebraic}${m.toAlgebraic}${m.promotion?.name ?? ''}')
            .toSet();
        final actual = ours.legalMoves().map(moveToUci).toSet();
        expect(actual, expected, reason: 'game $game ply $ply ${theirs.fen}');
        final pick = expected.elementAt(random.nextInt(expected.length));
        expect(ours.playUci(pick), isTrue);
        theirs.move({
          'from': pick.substring(0, 2),
          'to': pick.substring(2, 4),
          if (pick.length == 5) 'promotion': pick[4],
        });
      }
    }
  });
}
