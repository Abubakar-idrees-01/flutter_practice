// MateMind's own chess engine: board, move generation and make/unmake.
//
// The board is "0x88": 128 cells where a square is (row * 16 + file) and
// row 0 is rank 8. A square is off the board when (sq & 0x88) != 0, which
// makes edge checks a single AND. a8 = 0x00, h8 = 0x07, a1 = 0x70, h1 = 0x77.
//
// This is separate from the `chess` package on purpose: the search visits
// millions of positions, so everything here is plain ints with no
// allocation per move.

import 'dart:math';

// Piece types and colours. A piece is (colour << 3) | type; 0 is empty.
const int pawn = 1, knight = 2, bishop = 3, rook = 4, queen = 5, king = 6;
const int white = 0, black = 1;

int pieceOf(int colour, int type) => (colour << 3) | type;
int typeOf(int piece) => piece & 7;
int colourOf(int piece) => piece >> 3;

// Move flags.
const int flagCapture = 1,
    flagEnPassant = 2,
    flagCastle = 4,
    flagDoublePush = 8;

// A move is one int: from | to << 7 | promotion type << 14 | flags << 17.
int encodeMove(int from, int to, {int promotion = 0, int flags = 0}) =>
    from | (to << 7) | (promotion << 14) | (flags << 17);
int moveFrom(int m) => m & 0x7f;
int moveTo(int m) => (m >> 7) & 0x7f;
int movePromotion(int m) => (m >> 14) & 7;
int moveFlags(int m) => (m >> 17) & 0xf;
bool isCapture(int m) => (moveFlags(m) & flagCapture) != 0;

// Castling rights.
const int castleWK = 1, castleWQ = 2, castleBK = 4, castleBQ = 8;

const knightSteps = [-33, -31, -18, -14, 14, 18, 31, 33];
const kingSteps = [-17, -16, -15, -1, 1, 15, 16, 17];
const bishopSteps = [-17, -15, 15, 17];
const rookSteps = [-16, -1, 1, 16];

const _e1 = 0x74, _e8 = 0x04, _a1 = 0x70, _h1 = 0x77, _a8 = 0x00, _h8 = 0x07;

/// Castling rights kept after a piece moves from or to each square.
final List<int> _castleKeep = () {
  final keep = List<int>.filled(128, 15);
  keep[_a1] = 15 & ~castleWQ;
  keep[_h1] = 15 & ~castleWK;
  keep[_e1] = 15 & ~(castleWK | castleWQ);
  keep[_a8] = 15 & ~castleBQ;
  keep[_h8] = 15 & ~castleBK;
  keep[_e8] = 15 & ~(castleBK | castleBQ);
  return keep;
}();

// Zobrist keys: one random number per (piece, square), side, castling and
// en-passant square. A position's hash is the XOR of the keys that apply.
final _random = Random(20261124);
int _key() =>
    (_random.nextInt(1 << 30) << 34) ^
    (_random.nextInt(1 << 30) << 17) ^
    _random.nextInt(1 << 30);
final List<int> _pieceKeys = List.generate(16 * 128, (_) => _key());
final int _sideKey = _key();
final List<int> _castleKeys = List.generate(16, (_) => _key());
final List<int> _epKeys = List.generate(128, (_) => _key());

String squareName(int sq) => '${'abcdefgh'[sq & 7]}${8 - (sq >> 4)}';

int squareFromName(String name) =>
    (8 - int.parse(name[1])) * 16 + 'abcdefgh'.indexOf(name[0]);

/// Long algebraic ("UCI") form of a move, e.g. "e2e4" or "e7e8q".
String moveToUci(int m) {
  final promo = movePromotion(m);
  return '${squareName(moveFrom(m))}${squareName(moveTo(m))}'
      '${promo == 0 ? '' : ' pnbrqk'[promo]}';
}

class Position {
  /// Starts from [fen], or the normal opening position.
  Position([String fen = startFen]) {
    _load(fen);
  }

  static const startFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  final List<int> board = List<int>.filled(128, 0);
  int side = white;
  int castling = 0;
  int epSquare = -1;
  int halfmoveClock = 0;
  int hash = 0;
  final List<int> kingSquare = [0, 0];

  // Undo stack: one entry per made move (or null move).
  final List<int> _undoMove = [];
  final List<int> _undoCaptured = [];
  final List<int> _undoCastling = [];
  final List<int> _undoEp = [];
  final List<int> _undoHalfmove = [];

  /// Hashes of every position so far, for repetition checks.
  final List<int> history = [];

  void _load(String fen) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    var sq = 0;
    for (final c in parts[0].split('')) {
      if (c == '/') {
        sq += 8; // jump to the next row of the 0x88 board
      } else if ('12345678'.contains(c)) {
        sq += int.parse(c);
      } else {
        final type = ' pnbrqk'.indexOf(c.toLowerCase());
        final colour = c == c.toUpperCase() ? white : black;
        board[sq] = pieceOf(colour, type);
        if (type == king) kingSquare[colour] = sq;
        sq++;
      }
    }
    side = parts.length > 1 && parts[1] == 'b' ? black : white;
    final rights = parts.length > 2 ? parts[2] : '-';
    castling =
        (rights.contains('K') ? castleWK : 0) |
        (rights.contains('Q') ? castleWQ : 0) |
        (rights.contains('k') ? castleBK : 0) |
        (rights.contains('q') ? castleBQ : 0);
    epSquare = parts.length > 3 && parts[3] != '-'
        ? squareFromName(parts[3])
        : -1;
    halfmoveClock = parts.length > 4 ? int.tryParse(parts[4]) ?? 0 : 0;
    hash = _computeHash();
    history.add(hash);
  }

  int _computeHash() {
    var h = 0;
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) == 0 && board[sq] != 0) {
        h ^= _pieceKeys[board[sq] * 128 + sq];
      }
    }
    if (side == black) h ^= _sideKey;
    h ^= _castleKeys[castling];
    if (epSquare >= 0) h ^= _epKeys[epSquare];
    return h;
  }

  /// Is [sq] attacked by any piece of [by]?
  bool isAttacked(int sq, int by) {
    // Pawns: a white pawn on p attacks p-15 and p-17.
    final pawnPiece = pieceOf(by, pawn);
    final pawnDir = by == white ? 1 : -1;
    for (final d in const [15, 17]) {
      final from = sq + d * pawnDir;
      if ((from & 0x88) == 0 && board[from] == pawnPiece) return true;
    }
    final knightPiece = pieceOf(by, knight);
    for (final d in knightSteps) {
      final from = sq + d;
      if ((from & 0x88) == 0 && board[from] == knightPiece) return true;
    }
    final kingPiece = pieceOf(by, king);
    for (final d in kingSteps) {
      final from = sq + d;
      if ((from & 0x88) == 0 && board[from] == kingPiece) return true;
    }
    final bishopPiece = pieceOf(by, bishop), rookPiece = pieceOf(by, rook);
    final queenPiece = pieceOf(by, queen);
    for (final d in bishopSteps) {
      var from = sq + d;
      while ((from & 0x88) == 0) {
        final p = board[from];
        if (p != 0) {
          if (p == bishopPiece || p == queenPiece) return true;
          break;
        }
        from += d;
      }
    }
    for (final d in rookSteps) {
      var from = sq + d;
      while ((from & 0x88) == 0) {
        final p = board[from];
        if (p != 0) {
          if (p == rookPiece || p == queenPiece) return true;
          break;
        }
        from += d;
      }
    }
    return false;
  }

  bool get inCheck => isAttacked(kingSquare[side], side ^ 1);

  /// Adds every pseudo-legal move (may leave the king in check) to [moves].
  /// With [capturesOnly], only captures and queen promotions.
  void generateMoves(List<int> moves, {bool capturesOnly = false}) {
    final us = side, them = side ^ 1;
    for (var from = 0; from < 128; from++) {
      if ((from & 0x88) != 0) {
        from += 7;
        continue;
      }
      final piece = board[from];
      if (piece == 0 || colourOf(piece) != us) continue;
      final type = typeOf(piece);

      if (type == pawn) {
        _pawnMoves(moves, from, us, them, capturesOnly);
      } else if (type == knight || type == king) {
        for (final d in type == knight ? knightSteps : kingSteps) {
          final to = from + d;
          if ((to & 0x88) != 0) continue;
          final target = board[to];
          if (target == 0) {
            if (!capturesOnly) moves.add(encodeMove(from, to));
          } else if (colourOf(target) == them) {
            moves.add(encodeMove(from, to, flags: flagCapture));
          }
        }
        if (type == king && !capturesOnly) {
          _castlingMoves(moves, from, us, them);
        }
      } else {
        final steps = type == bishop
            ? bishopSteps
            : type == rook
            ? rookSteps
            : kingSteps; // queen moves like a king, but slides
        for (final d in steps) {
          var to = from + d;
          while ((to & 0x88) == 0) {
            final target = board[to];
            if (target == 0) {
              if (!capturesOnly) moves.add(encodeMove(from, to));
            } else {
              if (colourOf(target) == them) {
                moves.add(encodeMove(from, to, flags: flagCapture));
              }
              break;
            }
            to += d;
          }
        }
      }
    }
  }

  void _pawnMoves(
    List<int> moves,
    int from,
    int us,
    int them,
    bool capturesOnly,
  ) {
    final forward = us == white ? -16 : 16;
    final startRow = us == white ? 6 : 1;
    final lastRow = us == white ? 0 : 7;

    void add(int to, int flags) {
      if (to >> 4 == lastRow) {
        if (capturesOnly) {
          moves.add(encodeMove(from, to, promotion: queen, flags: flags));
        } else {
          for (final promo in const [queen, rook, bishop, knight]) {
            moves.add(encodeMove(from, to, promotion: promo, flags: flags));
          }
        }
      } else {
        moves.add(encodeMove(from, to, flags: flags));
      }
    }

    final one = from + forward;
    if ((one & 0x88) == 0 && board[one] == 0) {
      if (!capturesOnly || one >> 4 == lastRow) add(one, 0);
      final two = one + forward;
      if (!capturesOnly && from >> 4 == startRow && board[two] == 0) {
        moves.add(encodeMove(from, two, flags: flagDoublePush));
      }
    }
    for (final d in const [-1, 1]) {
      final to = one + d;
      if ((to & 0x88) != 0) continue;
      final target = board[to];
      if (target != 0 && colourOf(target) == them) {
        add(to, flagCapture);
      } else if (to == epSquare) {
        moves.add(encodeMove(from, to, flags: flagCapture | flagEnPassant));
      }
    }
  }

  void _castlingMoves(List<int> moves, int from, int us, int them) {
    final kingSide = us == white ? castleWK : castleBK;
    final queenSide = us == white ? castleWQ : castleBQ;
    if ((castling & (kingSide | queenSide)) == 0 || isAttacked(from, them)) {
      return;
    }
    if ((castling & kingSide) != 0 &&
        board[from + 1] == 0 &&
        board[from + 2] == 0 &&
        !isAttacked(from + 1, them) &&
        !isAttacked(from + 2, them)) {
      moves.add(encodeMove(from, from + 2, flags: flagCastle));
    }
    if ((castling & queenSide) != 0 &&
        board[from - 1] == 0 &&
        board[from - 2] == 0 &&
        board[from - 3] == 0 &&
        !isAttacked(from - 1, them) &&
        !isAttacked(from - 2, them)) {
      moves.add(encodeMove(from, from - 2, flags: flagCastle));
    }
  }

  /// Every legal move in this position.
  List<int> legalMoves() {
    final pseudo = <int>[];
    generateMoves(pseudo);
    final legal = <int>[];
    for (final m in pseudo) {
      if (makeMove(m)) {
        legal.add(m);
        unmakeMove();
      }
    }
    return legal;
  }

  void _put(int sq, int piece) {
    board[sq] = piece;
    hash ^= _pieceKeys[piece * 128 + sq];
  }

  void _clear(int sq) {
    hash ^= _pieceKeys[board[sq] * 128 + sq];
    board[sq] = 0;
  }

  /// Plays [m]. Returns false (and leaves the position unchanged) if it
  /// would leave the mover's king in check.
  bool makeMove(int m) {
    final from = moveFrom(m), to = moveTo(m), flags = moveFlags(m);
    final us = side;
    final piece = board[from];

    _undoMove.add(m);
    _undoCastling.add(castling);
    _undoEp.add(epSquare);
    _undoHalfmove.add(halfmoveClock);
    history.add(hash); // placeholder, replaced below with the new hash

    var captured = 0;
    if ((flags & flagEnPassant) != 0) {
      final capSq = to + (us == white ? 16 : -16);
      captured = board[capSq];
      _clear(capSq);
    } else if (board[to] != 0) {
      captured = board[to];
      _clear(to);
    }
    _undoCaptured.add(captured);

    _clear(from);
    final promo = movePromotion(m);
    _put(to, promo == 0 ? piece : pieceOf(us, promo));

    if ((flags & flagCastle) != 0) {
      final kingSide = to > from;
      final rookFrom = kingSide ? from + 3 : from - 4;
      final rookTo = kingSide ? from + 1 : from - 1;
      final rookPiece = board[rookFrom];
      _clear(rookFrom);
      _put(rookTo, rookPiece);
    }
    if (typeOf(piece) == king) kingSquare[us] = to;

    hash ^= _castleKeys[castling];
    castling &= _castleKeep[from] & _castleKeep[to];
    hash ^= _castleKeys[castling];

    if (epSquare >= 0) hash ^= _epKeys[epSquare];
    epSquare = (flags & flagDoublePush) != 0 ? (from + to) >> 1 : -1;
    if (epSquare >= 0) hash ^= _epKeys[epSquare];

    halfmoveClock = (typeOf(piece) == pawn || captured != 0)
        ? 0
        : halfmoveClock + 1;
    side ^= 1;
    hash ^= _sideKey;
    history[history.length - 1] = hash;

    if (isAttacked(kingSquare[us], side)) {
      unmakeMove();
      return false;
    }
    return true;
  }

  void unmakeMove() {
    final m = _undoMove.removeLast();
    final captured = _undoCaptured.removeLast();
    final from = moveFrom(m), to = moveTo(m), flags = moveFlags(m);
    history.removeLast();
    side ^= 1;
    final us = side;

    final moved = movePromotion(m) == 0 ? board[to] : pieceOf(us, pawn);
    board[to] = 0;
    board[from] = moved;
    if (typeOf(moved) == king) kingSquare[us] = from;

    if ((flags & flagEnPassant) != 0) {
      board[to + (us == white ? 16 : -16)] = captured;
    } else if (captured != 0) {
      board[to] = captured;
    }
    if ((flags & flagCastle) != 0) {
      final kingSide = to > from;
      final rookFrom = kingSide ? from + 3 : from - 4;
      final rookTo = kingSide ? from + 1 : from - 1;
      board[rookFrom] = board[rookTo];
      board[rookTo] = 0;
    }

    castling = _undoCastling.removeLast();
    epSquare = _undoEp.removeLast();
    halfmoveClock = _undoHalfmove.removeLast();
    hash = history.last;
  }

  /// "Passes" the turn — used by the search to test if a position is so
  /// good that even giving the opponent a free move does not help them.
  void makeNullMove() {
    _undoMove.add(0);
    _undoCaptured.add(0);
    _undoCastling.add(castling);
    _undoEp.add(epSquare);
    _undoHalfmove.add(halfmoveClock);
    if (epSquare >= 0) hash ^= _epKeys[epSquare];
    epSquare = -1;
    side ^= 1;
    hash ^= _sideKey;
    halfmoveClock++;
    history.add(hash);
  }

  void unmakeNullMove() {
    _undoMove.removeLast();
    _undoCaptured.removeLast();
    history.removeLast();
    side ^= 1;
    castling = _undoCastling.removeLast();
    epSquare = _undoEp.removeLast();
    halfmoveClock = _undoHalfmove.removeLast();
    hash = history.last;
  }

  /// Has this position appeared before (since the last capture or pawn
  /// move)? Inside a search one repeat is treated as a draw.
  bool get isRepetition {
    final last = history.length - 1;
    final stop = max(0, last - halfmoveClock);
    for (var i = last - 2; i >= stop; i -= 2) {
      if (history[i] == hash) return true;
    }
    return false;
  }

  /// Plays a move given in UCI form ("e2e4", "e7e8q"). Returns false if it
  /// is not legal here.
  bool playUci(String uci) {
    for (final m in legalMoves()) {
      if (moveToUci(m) == uci) return makeMove(m);
    }
    return false;
  }

  /// Counts leaf positions [depth] moves ahead — the standard test that
  /// move generation is exactly right.
  int perft(int depth) {
    if (depth == 0) return 1;
    final moves = <int>[];
    generateMoves(moves);
    var nodes = 0;
    for (final m in moves) {
      if (!makeMove(m)) continue;
      nodes += depth == 1 ? 1 : perft(depth - 1);
      unmakeMove();
    }
    return nodes;
  }
}
