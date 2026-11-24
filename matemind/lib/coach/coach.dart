import 'dart:math';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../engine/analysis.dart';
import '../engine/search.dart';
import '../game/chess_game.dart';
import '../openings/openings.dart';

/// How good a move was, from the engine's point of view.
enum MoveQuality {
  book('Book move', '', Color(0xFFB7A27A), Icons.menu_book_rounded),
  best('Best move', '', Color(0xFF5FC98A), Icons.star_rounded),
  excellent('Excellent', '', Color(0xFF7FC7A4), Icons.thumb_up_alt_rounded),
  good('Good', '', Color(0xFF9FB8CC), Icons.check_circle_rounded),
  inaccuracy('Inaccuracy', '?!', Color(0xFFE8C14A), Icons.help_rounded),
  mistake('Mistake', '?', Color(0xFFEE9048), Icons.error_rounded),
  blunder('Blunder', '??', Color(0xFFE5675C), Icons.cancel_rounded);

  const MoveQuality(this.label, this.symbol, this.color, this.icon);

  final String label;

  /// Chess annotation: "!", "?!", "?", "??".
  final String symbol;
  final Color color;
  final IconData icon;

  bool get isBad => index >= inaccuracy.index;
}

/// The coach's verdict on one move.
@immutable
class CoachNote {
  const CoachNote({
    required this.quality,
    required this.message,
    required this.played,
    required this.playedSan,
    required this.best,
    required this.bestSan,
    required this.scoreAfter,
    required this.winDrop,
  });

  final MoveQuality quality;

  /// One or two friendly sentences, e.g. "Nd5 was a fork, attacking ...".
  final String message;

  final String played;
  final String playedSan;

  /// The engine's choice (UCI and SAN), null if there was no position to judge.
  final String? best;
  final String? bestSan;

  /// Score after the move, for the player who moved (centipawns).
  final int scoreAfter;

  /// How much of the winning chance the move gave away (0 to 2).
  final double winDrop;

  bool get playedBest => best == null || best == played || quality == MoveQuality.book;
}

/// Chance of winning on a −1 … +1 scale for a centipawn score (the same
/// curve Lichess uses, so the labels feel familiar).
double winChance(int cp) {
  if (isMateScore(cp)) return cp > 0 ? 1 : -1;
  final c = cp.clamp(-1000, 1000);
  return 2 / (1 + exp(-0.00368208 * c)) - 1;
}

/// Short score text for the player who moved: "+1.4", "−0.3", "Mate in 3".
String scoreText(int cp) {
  if (isMateScore(cp)) {
    final plies = mateScore - cp.abs();
    final moves = (plies + 1) ~/ 2;
    return cp > 0 ? 'Mate in $moves' : 'Mated in $moves';
  }
  final pawns = (cp / 100).toStringAsFixed(1);
  return cp >= 0 ? '+$pawns' : '−${pawns.substring(1)}';
}

/// What the coach needs to judge one move.
@immutable
class CoachRequest {
  const CoachRequest({
    required this.startFen,
    required this.movesBefore,
    required this.played,
    this.timeMs = 350,
    this.maxDepth = 64,
  });

  final String startFen;
  final List<String> movesBefore;
  final String played;
  final int timeMs;
  final int maxDepth;
}

/// Looks at the position before and after the move and judges it. The
/// "after" search is one ply shallower so both views see equally far ahead.
CoachNote coachMove(CoachRequest r) {
  final before = evaluatePosition(EvalRequest(
    startFen: r.startFen,
    moves: r.movesBefore,
    timeMs: r.timeMs,
    maxDepth: r.maxDepth,
  ));
  final after = evaluatePosition(EvalRequest(
    startFen: r.startFen,
    moves: [...r.movesBefore, r.played],
    timeMs: r.timeMs * 4, // the depth cap below is what limits it
    maxDepth: max(1, before.depth - 1),
  ));
  final note = judgeMove(
    startFen: r.startFen,
    movesBefore: r.movesBefore,
    played: r.played,
    before: before,
    after: after,
  );
  // Opening theory is "book", whatever a quick search thinks of it.
  if (r.startFen == ChessGame.standardStart && OpeningBook.contains(r.movesBefore, r.played)) {
    final opening = OpeningBook.name([...r.movesBefore, r.played]);
    return CoachNote(
      quality: MoveQuality.book,
      message: opening == null
          ? 'Book move: a well-known opening move.'
          : 'Book move. This is the ${opening.name}.',
      played: note.played,
      playedSan: note.playedSan,
      best: note.best,
      bestSan: note.bestSan,
      scoreAfter: note.scoreAfter,
      winDrop: 0,
    );
  }
  return note;
}

/// [coachMove] on a background isolate.
Future<CoachNote> coachMoveInBackground(CoachRequest r) => compute(coachMove, r);

/// Judges [played], the move made after [movesBefore] from [startFen].
/// [before] is the engine's view before the move, [after] the view after it
/// (from the opponent's side).
CoachNote judgeMove({
  required String startFen,
  required List<String> movesBefore,
  required String played,
  required PositionEval before,
  required PositionEval after,
}) {
  final board = _replay(startFen, movesBefore);
  final mover = board.turn;
  final playedSan = _san(board, played) ?? played;
  final best = before.best;
  final bestSan = best == null ? null : _san(board, best);

  final bestScore = before.score;
  final playedIsBest = best == null || best == played;
  var playedScore = playedIsBest ? max(bestScore, -after.score) : -after.score;
  // Search noise can make the played move look better than "best".
  if (playedScore > bestScore && !isMateScore(bestScore)) playedScore = bestScore;
  final drop = max(0.0, winChance(bestScore) - winChance(playedScore));

  var quality = playedIsBest
      ? MoveQuality.best
      : drop < 0.02
          ? MoveQuality.excellent
          : drop < 0.08
              ? MoveQuality.good
              : drop < 0.18
                  ? MoveQuality.inaccuracy
                  : drop < 0.3
                      ? MoveQuality.mistake
                      : MoveQuality.blunder;

  // Missing a forced mate is worth flagging even if you are still winning.
  final missedMate = !playedIsBest && (before.mateIn ?? 0) > 0 && (-after.score) < mateScore - 1000;
  if (missedMate) {
    final floor = before.mateIn == 1 ? MoveQuality.mistake : MoveQuality.inaccuracy;
    if (quality.index < floor.index) quality = floor;
  }

  final afterBoard = _replay(startFen, [...movesBefore, played]);
  final message = quality.isBad
      ? _whyBad(board, afterBoard, mover, playedSan, best, bestSan, before, after, missedMate)
      : _praise(board, afterBoard, quality, playedSan, best, bestSan, played);

  return CoachNote(
    quality: quality,
    message: message,
    played: played,
    playedSan: playedSan,
    best: best,
    bestSan: bestSan,
    scoreAfter: playedScore,
    winDrop: drop,
  );
}

String _praise(ch.Chess board, ch.Chess afterBoard, MoveQuality quality, String playedSan,
    String? best, String? bestSan, String played) {
  if (afterBoard.in_checkmate) return 'Checkmate! Beautifully finished.';
  switch (quality) {
    case MoveQuality.best:
      final taken = _captured(board, played);
      if (taken != null) return 'Best move! $playedSan wins the ${_name(taken)}.';
      if (afterBoard.in_check) return 'Best move! $playedSan keeps the king under pressure.';
      return 'Best move! That is exactly what I would play.';
    case MoveQuality.excellent:
      return 'Excellent. Just as strong as $bestSan.';
    default:
      return 'Good move. $bestSan was a little more precise.';
  }
}

String _whyBad(
  ch.Chess board,
  ch.Chess afterBoard,
  ch.Color mover,
  String playedSan,
  String? best,
  String? bestSan,
  PositionEval before,
  PositionEval after,
  bool missedMate,
) {
  final reply = after.best;
  final replySan = reply == null ? null : _san(afterBoard, reply);
  final theyMate = after.mateIn;
  final better = bestSan == null ? '' : ' $bestSan was better.';

  // 1. The move allows a checkmate.
  if (replySan != null && theyMate != null && theyMate > 0) {
    return theyMate == 1
        ? 'This allows $replySan, which is checkmate.$better'
        : 'This lets your opponent force checkmate, starting with $replySan.$better';
  }
  // 2. A mate was missed.
  if (missedMate && bestSan != null) {
    final n = before.mateIn!;
    return n == 1 ? '$bestSan was checkmate!' : '$bestSan started a forced checkmate in $n.';
  }
  // 3. The move drops material.
  if (reply != null && replySan != null) {
    final taken = _captured(afterBoard, reply);
    if (taken != null && taken != ch.PieceType.PAWN) {
      return 'After $playedSan, your opponent can play $replySan and win your ${_name(taken)}.$better';
    }
  }
  if (best != null && bestSan != null) {
    // 4. The best move was a fork.
    final fork = _forkTargets(board, best, mover);
    if (fork.length >= 2) {
      return '$bestSan was a fork, attacking the ${_name(fork[0])} and the ${_name(fork[1])} at once.';
    }
    // 5. The best move won material.
    final taken = _captured(board, best);
    if (taken != null) return '$bestSan wins a ${_name(taken)}.';
    // 6. The best move was a strong check.
    final afterBest = _replayFrom(board, best);
    if (afterBest != null && afterBest.in_check) return '$bestSan, with check, was stronger.';
    // 7. Material lost to a pawn grab.
    if (reply != null && _captured(afterBoard, reply) == ch.PieceType.PAWN) {
      return 'This loses a pawn to $replySan. $bestSan was better.';
    }
    return '$bestSan was stronger: it ${before.score > 100 ? 'keeps your advantage' : before.score < -100 ? 'holds on better' : 'keeps the balance'}.';
  }
  return 'There was a stronger move here.';
}

/// Pieces the piece that just moved with [uci] would attack next turn,
/// if they are worth more than it (or are the king).
List<ch.PieceType> _forkTargets(ch.Chess board, String uci, ch.Color mover) {
  final after = _replayFrom(board, uci);
  if (after == null) return const [];
  final square = uci.substring(2, 4);
  final attacker = after.get(square);
  if (attacker == null) return const [];
  final attackerValue = _value(attacker.type);
  final targets = <ch.PieceType>[];
  for (final target in _attacks(after, square, attacker)) {
    final piece = after.get(target);
    if (piece == null || piece.color == mover) continue;
    if (piece.type == ch.PieceType.KING || _value(piece.type) > attackerValue) {
      targets.add(piece.type);
    }
  }
  targets.sort((a, b) => _value(b).compareTo(_value(a)));
  return targets;
}

/// Squares a piece on [square] attacks (simple board geometry).
List<String> _attacks(ch.Chess board, String square, ch.Piece piece) {
  const files = 'abcdefgh';
  final f = files.indexOf(square[0]);
  final r = int.parse(square[1]) - 1;
  String? at(int df, int dr) {
    final nf = f + df, nr = r + dr;
    if (nf < 0 || nf > 7 || nr < 0 || nr > 7) return null;
    return '${files[nf]}${nr + 1}';
  }

  final out = <String>[];
  void steps(List<(int, int)> deltas) {
    for (final (df, dr) in deltas) {
      if (at(df, dr) case final sq?) out.add(sq);
    }
  }

  void slides(List<(int, int)> deltas) {
    for (final (df, dr) in deltas) {
      for (var k = 1; k < 8; k++) {
        final sq = at(df * k, dr * k);
        if (sq == null) break;
        out.add(sq);
        if (board.get(sq) != null) break;
      }
    }
  }

  const straight = [(1, 0), (-1, 0), (0, 1), (0, -1)];
  const diagonal = [(1, 1), (1, -1), (-1, 1), (-1, -1)];
  switch (piece.type.name) {
    case 'p':
      final dir = piece.color == ch.Color.WHITE ? 1 : -1;
      steps([(1, dir), (-1, dir)]);
    case 'n':
      steps(const [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)]);
    case 'b':
      slides(diagonal);
    case 'r':
      slides(straight);
    case 'q':
      slides([...straight, ...diagonal]);
    default:
      steps([...straight, ...diagonal]);
  }
  return out;
}

ch.Chess _replay(String startFen, List<String> moves) {
  final c = ch.Chess.fromFEN(startFen);
  for (final m in moves) {
    final move = _find(c, m);
    if (move == null) break;
    c.move(move);
  }
  return c;
}

ch.Chess? _replayFrom(ch.Chess board, String uci) {
  final c = ch.Chess.fromFEN(board.fen);
  final move = _find(c, uci);
  if (move == null) return null;
  c.move(move);
  return c;
}

ch.Move? _find(ch.Chess c, String uci) {
  final from = uci.substring(0, 2);
  final to = uci.substring(2, 4);
  final promo = uci.length > 4 ? uci[4] : null;
  for (final m in c.generate_moves({'square': from})) {
    if (m.toAlgebraic != to) continue;
    if (promo == null || m.promotion?.name == promo) return m;
  }
  return null;
}

String? _san(ch.Chess board, String uci) {
  final m = _find(board, uci);
  return m == null ? null : board.move_to_san(m);
}

ch.PieceType? _captured(ch.Chess board, String uci) => _find(board, uci)?.captured;

int _value(ch.PieceType t) => switch (t.name) {
      'p' => 1,
      'n' || 'b' => 3,
      'r' => 5,
      'q' => 9,
      _ => 100,
    };

String _name(ch.PieceType t) => switch (t.name) {
      'p' => 'pawn',
      'n' => 'knight',
      'b' => 'bishop',
      'r' => 'rook',
      'q' => 'queen',
      _ => 'king',
    };
