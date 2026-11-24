import 'package:flutter/foundation.dart';

import 'position.dart';
import 'search.dart';

/// Asks for the best move and score in the position reached by playing
/// [moves] from [startFen].
@immutable
class EvalRequest {
  const EvalRequest({
    required this.startFen,
    required this.moves,
    this.timeMs = 400,
    this.maxDepth = 64,
  });

  final String startFen;
  final List<String> moves;
  final int timeMs;

  /// Tests fix the depth (with a generous [timeMs]) so results never
  /// depend on how busy the computer is.
  final int maxDepth;
}

/// The engine's view of one position.
@immutable
class PositionEval {
  const PositionEval({required this.best, required this.score, required this.depth});

  /// Best move (UCI), or null when the game is over in this position.
  final String? best;

  /// Centipawns for the side to move; near ±[mateScore] means mate.
  final int score;
  final int depth;

  bool get isMate => isMateScore(score);

  /// Moves until mate (positive: side to move mates; negative: gets mated).
  int? get mateIn {
    if (!isMate) return null;
    final plies = mateScore - score.abs();
    final moves = (plies + 1) ~/ 2;
    return score > 0 ? moves : -moves;
  }
}

/// Evaluates on the current thread (tests and the review loop's isolate).
PositionEval evaluatePosition(EvalRequest request) {
  final pos = Position(request.startFen);
  for (final uci in request.moves) {
    if (!pos.playUci(uci)) break;
  }
  final result = Searcher(pos).search(maxDepth: request.maxDepth, timeMs: request.timeMs);
  return PositionEval(
    best: result.move == 0 ? null : moveToUci(result.move),
    score: result.score,
    depth: result.depth,
  );
}

/// Evaluates on a background isolate so the screen stays smooth.
Future<PositionEval> evaluateInBackground(EvalRequest request) =>
    compute(evaluatePosition, request);
