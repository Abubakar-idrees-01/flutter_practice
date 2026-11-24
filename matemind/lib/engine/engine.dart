// The one entry point the app uses: "here is the game, how strong should
// you play — what's your move?". Thinking runs in a background isolate so
// the board never freezes.

import 'dart:math';

import 'package:flutter/foundation.dart';

import 'position.dart';
import 'search.dart';

/// How strongly the engine plays.
@immutable
class EngineStrength {
  const EngineStrength({
    required this.maxDepth,
    required this.timeMs,
    this.marginCp = 0,
    this.blunderChance = 0,
  });

  /// How many moves ahead it may look.
  final int maxDepth;

  /// Thinking time budget.
  final int timeMs;

  /// If above 0, plays a random move among those within this many
  /// centipawns of the best (better moves are more likely). This is what
  /// makes the easier bots play like humans of that level.
  final int marginCp;

  /// Chance of a careless random move.
  final double blunderChance;

  /// Full strength, used for hints and (later) the coach.
  static const full = EngineStrength(maxDepth: 64, timeMs: 1500);
}

@immutable
class EngineRequest {
  const EngineRequest({
    required this.startFen,
    required this.moves,
    required this.strength,
    required this.seed,
  });

  /// Where the game began, and every move since (UCI, e.g. "e2e4"), so the
  /// engine knows the history and avoids or seeks repetitions.
  final String startFen;
  final List<String> moves;
  final EngineStrength strength;
  final int seed;
}

@immutable
class EngineReply {
  const EngineReply({required this.move, required this.score, required this.depth});

  /// UCI move, e.g. "g1f3" or "e7e8q".
  final String move;

  /// Centipawns for the side that is moving (positive = good for it).
  final int score;
  final int depth;

  bool get isMate => isMateScore(score);
}

/// Thinks on a background isolate. Null if there is no legal move.
Future<EngineReply?> thinkInBackground(EngineRequest request) =>
    compute(think, request);

/// Same as [thinkInBackground] but on the current thread (tests, tools).
EngineReply? think(EngineRequest request) {
  final pos = Position(request.startFen);
  for (final uci in request.moves) {
    if (!pos.playUci(uci)) break;
  }
  final legal = pos.legalMoves();
  if (legal.isEmpty) return null;

  final strength = request.strength;
  final random = Random(request.seed);
  final searcher = Searcher(pos);

  if (strength.blunderChance > 0 && random.nextDouble() < strength.blunderChance) {
    final m = legal[random.nextInt(legal.length)];
    return EngineReply(move: moveToUci(m), score: 0, depth: 0);
  }

  if (strength.marginCp > 0) {
    final scored = searcher.scoreAllMoves(strength.maxDepth);
    final best = scored.map((e) => e.$2).reduce(max);
    // Never pick a move that throws away a forced mate or walks into one
    // when the best move doesn't.
    final candidates = [
      for (final (m, s) in scored)
        if (s >= best - strength.marginCp && (isMateScore(s) == isMateScore(best) || s >= best))
          (m, s),
    ];
    // Weight: the best move counts most, the edge of the margin least.
    final weights = [for (final (_, s) in candidates) strength.marginCp - (best - s) + 10];
    var pick = random.nextInt(weights.reduce((a, b) => a + b));
    for (var i = 0; i < candidates.length; i++) {
      pick -= weights[i];
      if (pick < 0) {
        final (m, s) = candidates[i];
        return EngineReply(move: moveToUci(m), score: s, depth: strength.maxDepth);
      }
    }
  }

  final result = searcher.search(maxDepth: strength.maxDepth, timeMs: strength.timeMs);
  return EngineReply(move: moveToUci(result.move), score: result.score, depth: result.depth);
}
