import 'dart:math';

import 'package:flutter/foundation.dart';

import '../game/chess_game.dart';

/// A well-known opening line to learn, from the normal start position.
@immutable
class Opening {
  const Opening({
    required this.name,
    required this.side,
    required this.moves,
    required this.idea,
  });

  final String name;

  /// The side this opening is chosen by (the side you train).
  final Side side;

  /// The main line in engine form, e.g. ["e2e4", "e7e5", ...].
  final List<String> moves;

  /// What the opening is about, in a sentence or two.
  final String idea;
}

const openings = [
  // ---- For White ----
  Opening(
    name: 'Italian Game',
    side: Side.white,
    moves: ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'f8c5', 'c2c3', 'g8f6', 'd2d4', 'e5d4'],
    idea: 'Develop quickly, aim the bishop at f7, then build a big centre with c3 and d4.',
  ),
  Opening(
    name: 'Ruy Lopez',
    side: Side.white,
    moves: ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1b5', 'a7a6', 'b5a4', 'g8f6', 'e1g1', 'f8e7',
      'f1e1', 'b7b5', 'a4b3', 'd7d6', 'c2c3', 'e8g8'],
    idea: 'Pressure the knight that defends e5, castle early and prepare d4 with c3.',
  ),
  Opening(
    name: 'Scotch Game',
    side: Side.white,
    moves: ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'd2d4', 'e5d4', 'f3d4', 'g8f6', 'd4c6', 'b7c6',
      'e4e5', 'd8e7', 'd1e2', 'f6d5', 'c2c4'],
    idea: 'Open the centre at once with d4 and use the extra space to attack.',
  ),
  Opening(
    name: "Queen's Gambit Declined",
    side: Side.white,
    moves: ['d2d4', 'd7d5', 'c2c4', 'e7e6', 'b1c3', 'g8f6', 'c1g5', 'f8e7', 'e2e3', 'e8g8',
      'g1f3'],
    idea: 'Offer the c-pawn to win the centre, pin the knight with Bg5 and develop calmly.',
  ),
  Opening(
    name: 'London System',
    side: Side.white,
    moves: ['d2d4', 'd7d5', 'c1f4', 'g8f6', 'e2e3', 'e7e6', 'g1f3', 'c7c5', 'c2c3', 'b8c6',
      'b1d2', 'f8d6', 'f4g3'],
    idea: 'A solid set-up you can play against almost anything: Bf4, e3, c3, Nf3, Nbd2.',
  ),
  Opening(
    name: 'English Opening',
    side: Side.white,
    moves: ['c2c4', 'e7e5', 'b1c3', 'g8f6', 'g2g3', 'd7d5', 'c4d5', 'f6d5', 'f1g2', 'd5b6'],
    idea: 'Control d5 from the side and use the long-diagonal bishop on g2.',
  ),
  Opening(
    name: "King's Gambit",
    side: Side.white,
    moves: ['e2e4', 'e7e5', 'f2f4', 'e5f4', 'g1f3', 'g7g5', 'h2h4', 'g5g4', 'f3e5'],
    idea: 'An old, wild gambit: give a pawn to open the f-file and attack quickly.',
  ),
  // ---- For Black ----
  Opening(
    name: 'Sicilian Najdorf',
    side: Side.black,
    moves: ['e2e4', 'c7c5', 'g1f3', 'd7d6', 'd2d4', 'c5d4', 'f3d4', 'g8f6', 'b1c3', 'a7a6'],
    idea: 'Fight for the centre from the side; a6 keeps knights and bishops off b5.',
  ),
  Opening(
    name: 'Sicilian Dragon',
    side: Side.black,
    moves: ['e2e4', 'c7c5', 'g1f3', 'd7d6', 'd2d4', 'c5d4', 'f3d4', 'g8f6', 'b1c3', 'g7g6'],
    idea: 'Put the bishop on the long diagonal (g7), where it breathes fire at the centre.',
  ),
  Opening(
    name: 'French Defence',
    side: Side.black,
    moves: ['e2e4', 'e7e6', 'd2d4', 'd7d5', 'b1c3', 'g8f6', 'c1g5', 'f8e7', 'e4e5', 'f6d7'],
    idea: 'A strong pawn chain (e6, d5), then hit White\'s centre with ...c5 and ...f6.',
  ),
  Opening(
    name: 'Caro-Kann Defence',
    side: Side.black,
    moves: ['e2e4', 'c7c6', 'd2d4', 'd7d5', 'b1c3', 'd5e4', 'c3e4', 'c8f5', 'e4g3', 'f5g6',
      'h2h4', 'h7h6'],
    idea: 'Solid and safe: support d5 with c6 and develop the light bishop before ...e6.',
  ),
  Opening(
    name: 'Scandinavian Defence',
    side: Side.black,
    moves: ['e2e4', 'd7d5', 'e4d5', 'd8d5', 'b1c3', 'd5a5', 'd2d4', 'g8f6', 'g1f3', 'c8f5'],
    idea: 'Challenge e4 at once; the queen comes out early but finds a safe home on a5.',
  ),
  Opening(
    name: 'Petrov Defence',
    side: Side.black,
    moves: ['e2e4', 'e7e5', 'g1f3', 'g8f6', 'f3e5', 'd7d6', 'e5f3', 'f6e4', 'd2d4', 'd6d5'],
    idea: 'Answer attack with counter-attack on e4. Remember: ...d6 first, then take on e4.',
  ),
  Opening(
    name: "King's Indian Defence",
    side: Side.black,
    moves: ['d2d4', 'g8f6', 'c2c4', 'g7g6', 'b1c3', 'f8g7', 'e2e4', 'd7d6', 'g1f3', 'e8g8',
      'f1e2', 'e7e5'],
    idea: 'Let White take the centre, castle quickly, then strike back with ...e5.',
  ),
  Opening(
    name: 'Nimzo-Indian Defence',
    side: Side.black,
    moves: ['d2d4', 'g8f6', 'c2c4', 'e7e6', 'b1c3', 'f8b4', 'e2e3', 'e8g8', 'f1d3', 'd7d5'],
    idea: 'Pin the c3 knight so White can\'t easily play e4; you may give the bishop for it.',
  ),
  Opening(
    name: 'Slav Defence',
    side: Side.black,
    moves: ['d2d4', 'd7d5', 'c2c4', 'c7c6', 'g1f3', 'g8f6', 'b1c3', 'd5c4', 'a2a4', 'c8f5'],
    idea: 'Hold d5 with the c-pawn, and keep the light bishop free to come out to f5.',
  ),
  Opening(
    name: "Queen's Gambit Accepted",
    side: Side.black,
    moves: ['d2d4', 'd7d5', 'c2c4', 'd5c4', 'g1f3', 'g8f6', 'e2e3', 'e7e6', 'f1c4', 'c7c5'],
    idea: 'Take the pawn, don\'t cling to it, and hit the centre with ...c5.',
  ),
];

/// All opening lines as a tree: what has been played next after a sequence.
abstract final class OpeningBook {
  static final Map<String, Map<String, int>> _next = () {
    final map = <String, Map<String, int>>{};
    for (final o in openings) {
      for (var i = 0; i < o.moves.length; i++) {
        final key = o.moves.sublist(0, i).join(' ');
        final options = map.putIfAbsent(key, () => {});
        options[o.moves[i]] = (options[o.moves[i]] ?? 0) + 1;
      }
    }
    return map;
  }();

  /// Whether [move] after [moves] is in the book.
  static bool contains(List<String> moves, String move) =>
      _next[moves.join(' ')]?.containsKey(move) ?? false;

  /// A book move after [moves], picked in proportion to how many lines use
  /// it, or null when the game has left the book.
  static String? pick(List<String> moves, Random random) {
    final options = _next[moves.join(' ')];
    if (options == null || options.isEmpty) return null;
    final total = options.values.reduce((a, b) => a + b);
    var r = random.nextInt(total);
    for (final entry in options.entries) {
      r -= entry.value;
      if (r < 0) return entry.key;
    }
    return options.keys.first;
  }

  /// The longest-matching opening for a game so far, or null.
  static Opening? name(List<String> moves) {
    Opening? best;
    var bestLength = 0;
    for (final o in openings) {
      var n = 0;
      while (n < moves.length && n < o.moves.length && moves[n] == o.moves[n]) {
        n++;
      }
      // Count a match only once the game is at least 2 plies into the line.
      if (n >= 2 && n > bestLength) {
        best = o;
        bestLength = n;
      }
    }
    return best;
  }
}
