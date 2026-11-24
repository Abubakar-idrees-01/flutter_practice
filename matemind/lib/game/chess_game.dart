import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';

/// The two sides of a chess game.
enum Side {
  white,
  black;

  Side get opponent => this == white ? black : white;
  String get label => this == white ? 'White' : 'Black';
}

/// The six kinds of chess piece, with their usual material value.
enum PieceKind {
  pawn(1, 'p'),
  knight(3, 'n'),
  bishop(3, 'b'),
  rook(5, 'r'),
  queen(9, 'q'),
  king(0, 'k');

  const PieceKind(this.value, this.letter);

  final int value;
  final String letter;

  static PieceKind fromLetter(String letter) =>
      values.firstWhere((k) => k.letter == letter);
}

/// A piece on the board.
@immutable
class BoardPiece {
  const BoardPiece(this.kind, this.side);

  final PieceKind kind;
  final Side side;
}

/// How a finished game ended.
enum EndReason {
  checkmate('Checkmate'),
  stalemate('Stalemate'),
  threefoldRepetition('Threefold repetition'),
  fiftyMoveRule('50-move rule'),
  insufficientMaterial('Insufficient material'),
  resignation('Resignation'),
  agreement('Draw agreed'),
  timeout('Time out'),
  timeoutNoMaterial('Time out, but no mating material');

  const EndReason(this.label);

  final String label;
}

/// The result of a finished game. [winner] is null for a draw.
@immutable
class GameOutcome {
  const GameOutcome(this.reason, [this.winner]);

  final EndReason reason;
  final Side? winner;

  bool get isDraw => winner == null;

  String get title => isDraw ? 'Draw' : '${winner!.label} wins';
}

/// One half-move that has been played.
@immutable
class PlayedMove {
  const PlayedMove({
    required this.from,
    required this.to,
    required this.san,
    required this.side,
    this.captured,
    this.promotion,
  });

  final String from;
  final String to;

  /// Standard notation, e.g. "Nf3", "exd5", "O-O", "e8=Q+".
  final String san;
  final Side side;
  final PieceKind? captured;
  final PieceKind? promotion;

  /// Long algebraic form for the engine, e.g. "e2e4" or "e7e8q".
  String get uci => '$from$to${promotion?.letter ?? ''}';
}

/// A game of chess: the position, the move list and the result.
///
/// Every rule (legal moves, check, checkmate, stalemate, castling,
/// en passant, promotion and all draws) comes from the `chess` package.
/// This class turns it into a simple API for the screens.
class ChessGame extends ChangeNotifier {
  /// Starts from the normal opening position, or from [fen] if given
  /// (used by tests now and by puzzles later).
  ChessGame({String? fen})
    : startFen = fen ?? ch.Chess.DEFAULT_POSITION,
      _chess = fen == null ? ch.Chess() : ch.Chess.fromFEN(fen);

  /// The normal opening position.
  static const standardStart = ch.Chess.DEFAULT_POSITION;

  /// The position the game started from.
  final String startFen;

  ch.Chess _chess;
  final List<PlayedMove> _moves = [];
  GameOutcome? _outcome;

  static const files = 'abcdefgh';

  Side get turn => _sideOf(_chess.turn);
  List<PlayedMove> get moves => List.unmodifiable(_moves);
  PlayedMove? get lastMove => _moves.isEmpty ? null : _moves.last;
  GameOutcome? get outcome => _outcome;
  bool get isOver => _outcome != null;
  bool get inCheck => !isOver && _chess.in_check;
  String get fen => _chess.fen;

  /// Every move so far in engine form.
  List<String> get uciMoves => [for (final m in _moves) m.uci];

  /// The square of the king that is in check, if any.
  String? get checkedKingSquare {
    if (!_chess.in_check) return null;
    return ch.Chess.algebraic(_chess.kings[_chess.turn]);
  }

  BoardPiece? pieceAt(String square) {
    final piece = _chess.get(square);
    if (piece == null) return null;
    return BoardPiece(
      PieceKind.fromLetter(piece.type.name),
      _sideOf(piece.color),
    );
  }

  /// Squares the piece on [from] may legally move to.
  Set<String> legalTargets(String from) {
    if (isOver) return const {};
    return _legalMoves(from).map((m) => m.toAlgebraic).toSet();
  }

  /// Whether moving [from] → [to] is a pawn reaching the last rank.
  bool isPromotion(String from, String to) =>
      _legalMoves(from).any((m) => m.toAlgebraic == to && m.promotion != null);

  /// Plays a move. Returns false if it is not legal.
  /// [promotion] picks the new piece when a pawn promotes (queen if omitted).
  bool move(String from, String to, {PieceKind? promotion}) {
    if (isOver) return false;
    final wanted = (promotion ?? PieceKind.queen).letter;
    final candidates = _legalMoves(from).where((m) => m.toAlgebraic == to);
    ch.Move? chosen;
    for (final m in candidates) {
      if (m.promotion == null || m.promotion!.name == wanted) {
        chosen = m;
        break;
      }
    }
    if (chosen == null) return false;

    final san = _chess.move_to_san(chosen);
    _chess.move(chosen);
    _moves.add(
      PlayedMove(
        from: from,
        to: to,
        san: san,
        side: _sideOf(chosen.color),
        captured: chosen.captured == null
            ? null
            : PieceKind.fromLetter(chosen.captured!.name),
        promotion: chosen.promotion == null
            ? null
            : PieceKind.fromLetter(chosen.promotion!.name),
      ),
    );
    _outcome = _positionOutcome();
    notifyListeners();
    return true;
  }

  /// Plays a move in engine form ("e2e4", "e7e8q").
  bool playUci(String uci) => move(
    uci.substring(0, 2),
    uci.substring(2, 4),
    promotion: uci.length > 4 ? PieceKind.fromLetter(uci[4]) : null,
  );

  /// Takes back the last half-move. Not allowed after a resignation or
  /// an agreed draw, because those are decisions, not positions.
  bool get canUndo =>
      _moves.isNotEmpty &&
      switch (_outcome?.reason) {
        EndReason.resignation ||
        EndReason.agreement ||
        EndReason.timeout ||
        EndReason.timeoutNoMaterial => false,
        _ => true,
      };

  void undo() {
    if (!canUndo) return;
    _chess.undo_move();
    _moves.removeLast();
    _outcome = _positionOutcome();
    notifyListeners();
  }

  void resign(Side side) {
    if (isOver) return;
    _outcome = GameOutcome(EndReason.resignation, side.opponent);
    notifyListeners();
  }

  /// [side] ran out of time. The opponent wins, unless it has only its king
  /// left and so could never checkmate: then it is a draw.
  void flag(Side side) {
    if (isOver) return;
    final winner = side.opponent;
    _outcome = _hasOnlyKing(winner)
        ? const GameOutcome(EndReason.timeoutNoMaterial)
        : GameOutcome(EndReason.timeout, winner);
    notifyListeners();
  }

  bool _hasOnlyKing(Side side) {
    for (final rank in '12345678'.split('')) {
      for (final file in files.split('')) {
        final piece = pieceAt('$file$rank');
        if (piece != null &&
            piece.side == side &&
            piece.kind != PieceKind.king) {
          return false;
        }
      }
    }
    return true;
  }

  /// Ends the game for a reason decided elsewhere (an online game's server:
  /// resignation, time, agreed draw).
  void endWith(GameOutcome outcome) {
    if (isOver) return;
    _outcome = outcome;
    notifyListeners();
  }

  void agreeDraw() {
    if (isOver) return;
    _outcome = const GameOutcome(EndReason.agreement);
    notifyListeners();
  }

  void newGame() {
    _chess = ch.Chess.fromFEN(startFen);
    _moves.clear();
    _outcome = null;
    notifyListeners();
  }

  /// Pieces each side has captured, strongest first.
  List<PieceKind> capturedBy(Side side) {
    final taken = [
      for (final m in _moves)
        if (m.side == side && m.captured != null) m.captured!,
    ];
    taken.sort((a, b) => b.value.compareTo(a.value));
    return taken;
  }

  /// Material lead for [side] (e.g. +3 after winning a knight).
  /// Uses the pieces still on the board, so promotions count correctly.
  int materialLead(Side side) {
    var score = 0;
    for (final rank in '12345678'.split('')) {
      for (final file in files.split('')) {
        final piece = pieceAt('$file$rank');
        if (piece == null) continue;
        score += piece.side == side ? piece.kind.value : -piece.kind.value;
      }
    }
    return score;
  }

  List<ch.Move> _legalMoves(String from) =>
      _chess.generate_moves({'square': from});

  GameOutcome? _positionOutcome() {
    if (_chess.in_checkmate) {
      return GameOutcome(EndReason.checkmate, _sideOf(_chess.turn).opponent);
    }
    if (_chess.in_stalemate) return const GameOutcome(EndReason.stalemate);
    if (_chess.insufficient_material) {
      return const GameOutcome(EndReason.insufficientMaterial);
    }
    if (_chess.in_threefold_repetition) {
      return const GameOutcome(EndReason.threefoldRepetition);
    }
    if (_chess.half_moves >= 100) {
      return const GameOutcome(EndReason.fiftyMoveRule);
    }
    return null;
  }

  static Side _sideOf(ch.Color color) =>
      color == ch.Color.WHITE ? Side.white : Side.black;
}
