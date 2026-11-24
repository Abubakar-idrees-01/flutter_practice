import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/openings/openings.dart';

void main() {
  test('every opening line is legal from the start position', () {
    for (final o in openings) {
      final g = ChessGame();
      for (final m in o.moves) {
        expect(g.playUci(m), isTrue, reason: '${o.name}: $m');
      }
      // The line ends with the opponent's move or the trainee's own move,
      // and the trainee always makes the first decision for their side.
      expect(o.moves.length, greaterThan(6));
    }
  });

  test('names are unique', () {
    expect(openings.map((o) => o.name).toSet().length, openings.length);
  });

  test('the book knows the main lines and stops after them', () {
    expect(OpeningBook.contains([], 'e2e4'), isTrue);
    expect(OpeningBook.contains(['e2e4'], 'c7c5'), isTrue);
    expect(OpeningBook.contains(['e2e4'], 'a7a5'), isFalse);
    final r = Random(1);
    expect(OpeningBook.pick(['e2e4', 'e7e5', 'g1f3', 'b8c6'], r), anyOf('f1c4', 'f1b5', 'd2d4'));
    expect(OpeningBook.pick(['a2a3'], r), isNull);
  });

  test('openings are recognised by their moves', () {
    expect(OpeningBook.name(['e2e4', 'c7c5', 'g1f3', 'd7d6'])?.name, startsWith('Sicilian'));
    expect(OpeningBook.name(['e2e4', 'e7e6'])?.name, 'French Defence');
    expect(OpeningBook.name(['e2e4']), isNull);
  });
}
