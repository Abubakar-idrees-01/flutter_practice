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
    this.varietyPlies = 0,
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

  /// For the first this-many plies of a game, pick among near-equal good
  /// moves so a strong bot doesn't play the same opening every time.
  final int varietyPlies;

  /// The same strength but thinking for at most [ms] (when the clock is
  /// short). Bots limited by depth instead of time are fast and unchanged.
  EngineStrength withTimeLimit(int ms) => timeMs == 0 || timeMs <= ms
      ? this
      : EngineStrength(
          maxDepth: maxDepth,
          timeMs: ms < 50 ? 50 : ms,
          marginCp: marginCp,
          blunderChance: blunderChance,
          varietyPlies: varietyPlies,
        );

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
  const EngineReply({
    required this.move,
    required this.score,
    required this.depth,
  });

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

  if (strength.blunderChance > 0 &&
      random.nextDouble() < strength.blunderChance) {
    final m = legal[random.nextInt(legal.length)];
    return EngineReply(move: moveToUci(m), score: 0, depth: 0);
  }

  final variety = request.moves.length < strength.varietyPlies;
  final margin = variety ? 20 : strength.marginCp;
  if (margin > 0) {
    final depth = variety ? 4 : strength.maxDepth;
    final scored = searcher.scoreAllMoves(depth);
    final best = scored.map((e) => e.$2).reduce(max);
    // Never pick a move that throws away a forced mate or walks into one
    // when the best move doesn't.
    final candidates = [
      for (final (m, s) in scored)
        if (s >= best - margin &&
            (isMateScore(s) == isMateScore(best) || s >= best))
          (m, s),
    ];
    // Better moves are much more likely: every (margin / 4) centipawns
    // worse makes a move about 2.7× less likely to be chosen.
    final temperature = margin / 4;
    final weights = [
      for (final (_, s) in candidates) exp(-(best - s) / temperature),
    ];
    var pick = random.nextDouble() * weights.reduce((a, b) => a + b);
    for (var i = 0; i < candidates.length; i++) {
      pick -= weights[i];
      if (pick <= 0 || i == candidates.length - 1) {
        final (m, s) = candidates[i];
        return EngineReply(move: moveToUci(m), score: s, depth: depth);
      }
    }
  }

  final result = searcher.search(
    maxDepth: strength.maxDepth,
    timeMs: strength.timeMs,
  );
  return EngineReply(
    move: moveToUci(result.move),
    score: result.score,
    depth: result.depth,
  );
}
