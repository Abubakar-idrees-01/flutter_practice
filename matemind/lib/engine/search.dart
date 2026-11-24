// The engine's thinking: alpha-beta search with iterative deepening.
//
// Standard techniques, each one a big speed-up:
// - iterative deepening: search 1 move deep, then 2, 3 … until time runs out
// - transposition table: remember positions already searched
// - move ordering: best-guess move, captures (most valuable victim first),
//   "killer" moves and history, so cut-offs happen early
// - null-move pruning and late-move reductions: spend less time on moves
//   that are very likely bad
// - quiescence search: at the end of a line, keep looking at captures so
//   the engine never stops in the middle of an exchange

import 'dart:math';

import 'evaluate.dart';
import 'position.dart';

const int mateScore = 100000;
const int _infinity = 1000000;
const int _maxPly = 128;
const int _exact = 0, _lowerBound = 1, _upperBound = 2;

bool isMateScore(int score) => score.abs() > mateScore - 1000;

class SearchResult {
  const SearchResult(this.move, this.score, this.depth, this.nodes);

  /// The chosen move (encoded), or 0 if there are no legal moves.
  final int move;

  /// Centipawns for the side to move; near ±[mateScore] means mate.
  final int score;
  final int depth;
  final int nodes;
}

class Searcher {
  Searcher(this.pos, {int tableBits = 18})
    : _ttMask = (1 << tableBits) - 1,
      _ttKey = List<int>.filled(1 << tableBits, 0),
      _ttMove = List<int>.filled(1 << tableBits, 0),
      _ttScore = List<int>.filled(1 << tableBits, 0),
      _ttDepthFlag = List<int>.filled(1 << tableBits, 0);

  final Position pos;

  final int _ttMask;
  final List<int> _ttKey, _ttMove, _ttScore, _ttDepthFlag;

  final List<int> _killers = List<int>.filled(_maxPly * 2, 0);
  final List<int> _history = List<int>.filled(16 * 128, 0);
  final List<List<int>> _moves = List.generate(_maxPly, (_) => <int>[]);
  final List<List<int>> _scores = List.generate(_maxPly, (_) => <int>[]);

  final Stopwatch _clock = Stopwatch();
  int _timeLimitMs = 0;
  bool _canStop = false;
  bool _stopped = false;
  int _nodes = 0;
  int _rootBest = 0;

  /// Finds the best move, thinking up to [timeMs] (always finishes depth 1).
  SearchResult search({int maxDepth = 64, int timeMs = 1000}) {
    _clock
      ..reset()
      ..start();
    _timeLimitMs = timeMs;
    _stopped = false;
    _nodes = 0;

    final legal = pos.legalMoves();
    if (legal.isEmpty) {
      return SearchResult(0, pos.inCheck ? -mateScore : 0, 0, 0);
    }

    var best = legal.first, bestScore = 0, completed = 0;
    for (var depth = 1; depth <= maxDepth; depth++) {
      _canStop = depth > 1;
      _rootBest = 0;
      final score = _negamax(depth, -_infinity, _infinity, 0, false);
      if (_stopped) break;
      if (_rootBest != 0) best = _rootBest;
      bestScore = score;
      completed = depth;
      if (legal.length == 1 || isMateScore(score)) break;
      // The next depth takes several times longer; don't start what can't finish.
      if (_clock.elapsedMilliseconds > timeMs * 0.45) break;
    }
    return SearchResult(best, bestScore, completed, _nodes);
  }

  /// Scores every legal move with a full search [depth] deep (no time
  /// limit). Used by the weaker bots to choose among "good enough" moves.
  List<(int move, int score)> scoreAllMoves(int depth) {
    _stopped = false;
    _canStop = false;
    final results = <(int, int)>[];
    for (final m in pos.legalMoves()) {
      pos.makeMove(m);
      final score = -_negamax(depth - 1, -_infinity, _infinity, 1, true);
      pos.unmakeMove();
      results.add((m, score));
    }
    return results;
  }

  int _negamax(int depth, int alpha, int beta, int ply, bool allowNull) {
    if ((++_nodes & 1023) == 0 &&
        _canStop &&
        _clock.elapsedMilliseconds >= _timeLimitMs) {
      _stopped = true;
    }
    if (_stopped) return 0;
    final p = pos;

    if (ply > 0) {
      if (p.halfmoveClock >= 100 || p.isRepetition) return 0;
      // Mate-distance pruning: a shorter mate was already found elsewhere.
      alpha = max(alpha, -mateScore + ply);
      beta = min(beta, mateScore - ply - 1);
      if (alpha >= beta) return alpha;
    }

    final inCheck = p.inCheck;
    if (inCheck) depth++; // never stop searching while in check
    if (depth <= 0) return _quiesce(alpha, beta, ply);
    if (ply >= _maxPly - 1) return evaluate(p);

    // Transposition table.
    final slot = p.hash & _ttMask;
    var ttMove = 0;
    if (_ttKey[slot] == p.hash) {
      ttMove = _ttMove[slot];
      final storedDepth = _ttDepthFlag[slot] >> 2,
          flag = _ttDepthFlag[slot] & 3;
      if (ply > 0 && storedDepth >= depth) {
        final s = _scoreFromTable(_ttScore[slot], ply);
        if (flag == _exact ||
            (flag == _lowerBound && s >= beta) ||
            (flag == _upperBound && s <= alpha)) {
          return s;
        }
      }
    }

    final pvNode = beta - alpha > 1;

    // Null move: if passing still leaves us winning, this line is too good
    // for the opponent to allow — cut it short.
    if (allowNull &&
        !pvNode &&
        !inCheck &&
        depth >= 3 &&
        _hasPieces(p.side) &&
        evaluate(p) >= beta) {
      p.makeNullMove();
      final s = -_negamax(depth - 3, -beta, -beta + 1, ply + 1, false);
      p.unmakeNullMove();
      if (_stopped) return 0;
      if (s >= beta) return beta;
    }

    final moves = _moves[ply]..clear();
    p.generateMoves(moves);
    final scores = _scores[ply];
    _scoreMoves(moves, scores, ttMove, ply);

    final originalAlpha = alpha;
    var best = -_infinity, bestMove = 0, legal = 0;
    for (var i = 0; i < moves.length; i++) {
      _pickNext(moves, scores, i);
      final m = moves[i];
      final movingPiece = p.board[moveFrom(m)];
      if (!p.makeMove(m)) continue;
      legal++;
      final quiet = !isCapture(m) && movePromotion(m) == 0;

      int score;
      if (legal == 1) {
        score = -_negamax(depth - 1, -beta, -alpha, ply + 1, true);
      } else {
        // Late quiet moves are rarely best: search them shallower first.
        var reduction = 0;
        if (depth >= 3 && legal > 3 && quiet && !inCheck && !p.inCheck) {
          reduction = legal > 8 ? 2 : 1;
        }
        score = -_negamax(
          depth - 1 - reduction,
          -alpha - 1,
          -alpha,
          ply + 1,
          true,
        );
        if (score > alpha && reduction > 0) {
          score = -_negamax(depth - 1, -alpha - 1, -alpha, ply + 1, true);
        }
        if (score > alpha && score < beta) {
          score = -_negamax(depth - 1, -beta, -alpha, ply + 1, true);
        }
      }
      p.unmakeMove();
      if (_stopped) return 0;

      if (score > best) {
        best = score;
        bestMove = m;
        if (ply == 0) _rootBest = m;
        if (score > alpha) {
          alpha = score;
          if (alpha >= beta) {
            if (quiet) {
              if (_killers[ply * 2] != m) {
                _killers[ply * 2 + 1] = _killers[ply * 2];
                _killers[ply * 2] = m;
              }
              final h = movingPiece * 128 + moveTo(m);
              _history[h] = min(_history[h] + depth * depth, 600000);
            }
            break;
          }
        }
      }
    }

    if (legal == 0) return inCheck ? -mateScore + ply : 0; // mate or stalemate

    final flag = best >= beta
        ? _lowerBound
        : best > originalAlpha
        ? _exact
        : _upperBound;
    _ttKey[slot] = p.hash;
    _ttMove[slot] = bestMove;
    _ttScore[slot] = _scoreToTable(best, ply);
    _ttDepthFlag[slot] = (depth << 2) | flag;
    return best;
  }

  /// Only captures, until the position is quiet.
  int _quiesce(int alpha, int beta, int ply) {
    if ((++_nodes & 1023) == 0 &&
        _canStop &&
        _clock.elapsedMilliseconds >= _timeLimitMs) {
      _stopped = true;
    }
    if (_stopped) return 0;
    final p = pos;
    final standPat = evaluate(p);
    if (ply >= _maxPly - 1 || standPat >= beta) return standPat;
    if (standPat > alpha) alpha = standPat;

    final moves = _moves[ply]..clear();
    p.generateMoves(moves, capturesOnly: true);
    final scores = _scores[ply];
    _scoreMoves(moves, scores, 0, ply);

    for (var i = 0; i < moves.length; i++) {
      _pickNext(moves, scores, i);
      final m = moves[i];
      // Delta pruning: even winning this piece can't lift us to alpha.
      if (movePromotion(m) == 0 &&
          standPat + pieceValue[_victimType(m)] + 200 < alpha) {
        continue;
      }
      if (!p.makeMove(m)) continue;
      final score = -_quiesce(-beta, -alpha, ply + 1);
      p.unmakeMove();
      if (_stopped) return 0;
      if (score >= beta) return score;
      if (score > alpha) alpha = score;
    }
    return alpha;
  }

  int _victimType(int m) =>
      (moveFlags(m) & flagEnPassant) != 0 ? pawn : typeOf(pos.board[moveTo(m)]);

  void _scoreMoves(List<int> moves, List<int> scores, int ttMove, int ply) {
    scores.clear();
    final board = pos.board;
    final killer1 = ply < _maxPly ? _killers[ply * 2] : 0;
    final killer2 = ply < _maxPly ? _killers[ply * 2 + 1] : 0;
    for (final m in moves) {
      int s;
      if (m == ttMove) {
        s = 10000000;
      } else if (isCapture(m)) {
        // Most valuable victim, least valuable attacker.
        s = 1000000 + _victimType(m) * 10 - typeOf(board[moveFrom(m)]);
      } else if (movePromotion(m) != 0) {
        s = 900000 + movePromotion(m);
      } else if (m == killer1) {
        s = 800000;
      } else if (m == killer2) {
        s = 790000;
      } else {
        s = _history[board[moveFrom(m)] * 128 + moveTo(m)];
      }
      scores.add(s);
    }
  }

  /// Moves the best remaining move into slot [i] (cheaper than a full sort,
  /// because a cut-off usually comes after only a few moves).
  void _pickNext(List<int> moves, List<int> scores, int i) {
    var bestIndex = i;
    for (var j = i + 1; j < moves.length; j++) {
      if (scores[j] > scores[bestIndex]) bestIndex = j;
    }
    if (bestIndex != i) {
      final m = moves[i], s = scores[i];
      moves[i] = moves[bestIndex];
      scores[i] = scores[bestIndex];
      moves[bestIndex] = m;
      scores[bestIndex] = s;
    }
  }

  bool _hasPieces(int colour) {
    final board = pos.board;
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final piece = board[sq];
      if (piece != 0 && colourOf(piece) == colour) {
        final t = typeOf(piece);
        if (t != pawn && t != king) return true;
      }
    }
    return false;
  }

  // Mate scores are stored relative to the position, not the root.
  static int _scoreToTable(int s, int ply) =>
      s > mateScore - 1000 ? s + ply : (s < -mateScore + 1000 ? s - ply : s);
  static int _scoreFromTable(int s, int ply) =>
      s > mateScore - 1000 ? s - ply : (s < -mateScore + 1000 ? s + ply : s);
}
