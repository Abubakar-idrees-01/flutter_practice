import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One tactic to solve, from the Lichess puzzle database (CC0).
@immutable
class Puzzle {
  const Puzzle({
    required this.id,
    required this.fen,
    required this.moves,
    required this.rating,
    required this.themes,
  });

  final String id;

  /// The position before the opponent's last move.
  final String fen;

  /// moves[0] is the opponent's move that sets up the puzzle; after that the
  /// solver and the opponent take turns. The solver plays moves[1], [3], …
  final List<String> moves;
  final int rating;
  final List<String> themes;

  /// How many moves the solver must find.
  int get solverMoves => moves.length ~/ 2;

  static Puzzle? parse(String line) {
    final parts = line.split(',');
    if (parts.length < 4) return null;
    final rating = int.tryParse(parts[3]);
    if (rating == null) return null;
    return Puzzle(
      id: parts[0],
      fen: parts[1],
      moves: parts[2].split(' '),
      rating: rating,
      themes: parts.length > 4 && parts[4].isNotEmpty ? parts[4].split(' ') : const [],
    );
  }
}

/// All bundled puzzles.
class PuzzleBank {
  PuzzleBank(this.puzzles);

  final List<Puzzle> puzzles;

  static Future<PuzzleBank> load([AssetBundle? bundle]) async {
    final text = await (bundle ?? rootBundle).loadString('assets/puzzles/puzzles.csv');
    return PuzzleBank([
      for (final line in const LineSplitter().convert(text)) ?Puzzle.parse(line),
    ]);
  }

  /// A puzzle near [rating] that is not in [seen]. Looks in a ±100 window,
  /// widening it until something fits.
  Puzzle next(int rating, Set<String> seen, Random random) {
    for (var window = 100; window <= 3000; window += 100) {
      final options = [
        for (final p in puzzles)
          if ((p.rating - rating).abs() <= window && !seen.contains(p.id)) p,
      ];
      if (options.isNotEmpty) return options[random.nextInt(options.length)];
    }
    return puzzles[random.nextInt(puzzles.length)]; // seen them all
  }
}

/// The player's new puzzle rating after a puzzle (Elo). New players move
/// faster so they find their level quickly.
int newPuzzleRating({
  required int player,
  required int puzzle,
  required bool solved,
  required int played,
}) {
  final k = played < 20 ? 40 : 20;
  final expected = 1 / (1 + pow(10, (puzzle - player) / 400));
  final change = (k * ((solved ? 1 : 0) - expected)).round();
  return max(100, player + change);
}

/// "mateIn2" → "Mate in 2", "hangingPiece" → "Hanging piece".
String themeLabel(String theme) {
  const special = {
    'mateIn1': 'Mate in 1',
    'mateIn2': 'Mate in 2',
    'mateIn3': 'Mate in 3',
    'xRayAttack': 'X-ray attack',
    'enPassant': 'En passant',
  };
  if (special[theme] case final s?) return s;
  final words = theme.replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}');
  return words[0].toUpperCase() + words.substring(1);
}
