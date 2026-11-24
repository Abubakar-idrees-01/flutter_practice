// How good is a position? Scores are in centipawns (100 = one pawn) from
// the point of view of the side to move.
//
// Uses well-known piece values and piece-square tables (bonuses for good
// squares — knights in the centre, rooks on the 7th, a sheltered king),
// blended between middlegame and endgame by how much material is left.

import 'position.dart';

const pieceValue = [0, 100, 320, 330, 500, 900, 0];

// Tables are written from White's side, row 0 = rank 8 (like the board).
const _pawnTable = [
  0, 0, 0, 0, 0, 0, 0, 0, //
  50, 50, 50, 50, 50, 50, 50, 50,
  10, 10, 20, 30, 30, 20, 10, 10,
  5, 5, 10, 25, 25, 10, 5, 5,
  0, 0, 0, 20, 20, 0, 0, 0,
  5, -5, -10, 0, 0, -10, -5, 5,
  5, 10, 10, -20, -20, 10, 10, 5,
  0, 0, 0, 0, 0, 0, 0, 0,
];

// In the endgame, pawns are worth more the closer they are to promoting.
const _pawnEndTable = [
  0, 0, 0, 0, 0, 0, 0, 0, //
  90, 90, 90, 90, 90, 90, 90, 90,
  55, 55, 55, 55, 55, 55, 55, 55,
  30, 30, 30, 30, 30, 30, 30, 30,
  15, 15, 15, 15, 15, 15, 15, 15,
  5, 5, 5, 5, 5, 5, 5, 5,
  0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0,
];

const _knightTable = [
  -50, -40, -30, -30, -30, -30, -40, -50, //
  -40, -20, 0, 0, 0, 0, -20, -40,
  -30, 0, 10, 15, 15, 10, 0, -30,
  -30, 5, 15, 20, 20, 15, 5, -30,
  -30, 0, 15, 20, 20, 15, 0, -30,
  -30, 5, 10, 15, 15, 10, 5, -30,
  -40, -20, 0, 5, 5, 0, -20, -40,
  -50, -40, -30, -30, -30, -30, -40, -50,
];

const _bishopTable = [
  -20, -10, -10, -10, -10, -10, -10, -20, //
  -10, 0, 0, 0, 0, 0, 0, -10,
  -10, 0, 5, 10, 10, 5, 0, -10,
  -10, 5, 5, 10, 10, 5, 5, -10,
  -10, 0, 10, 10, 10, 10, 0, -10,
  -10, 10, 10, 10, 10, 10, 10, -10,
  -10, 5, 0, 0, 0, 0, 5, -10,
  -20, -10, -10, -10, -10, -10, -10, -20,
];

const _rookTable = [
  0, 0, 0, 0, 0, 0, 0, 0, //
  5, 10, 10, 10, 10, 10, 10, 5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  0, 0, 0, 5, 5, 0, 0, 0,
];

const _queenTable = [
  -20, -10, -10, -5, -5, -10, -10, -20, //
  -10, 0, 0, 0, 0, 0, 0, -10,
  -10, 0, 5, 5, 5, 5, 0, -10,
  -5, 0, 5, 5, 5, 5, 0, -5,
  0, 0, 5, 5, 5, 5, 0, -5,
  -10, 5, 5, 5, 5, 5, 0, -10,
  -10, 0, 5, 0, 0, 0, 0, -10,
  -20, -10, -10, -5, -5, -10, -10, -20,
];

// Middlegame king: stay castled behind pawns.
const _kingTable = [
  -30, -40, -40, -50, -50, -40, -40, -30, //
  -30, -40, -40, -50, -50, -40, -40, -30,
  -30, -40, -40, -50, -50, -40, -40, -30,
  -30, -40, -40, -50, -50, -40, -40, -30,
  -20, -30, -30, -40, -40, -30, -30, -20,
  -10, -20, -20, -20, -20, -20, -20, -10,
  20, 20, 0, 0, 0, 0, 20, 20,
  20, 30, 10, 0, 0, 10, 30, 20,
];

// Endgame king: come to the centre and fight.
const _kingEndTable = [
  -50, -40, -30, -20, -20, -30, -40, -50, //
  -30, -20, -10, 0, 0, -10, -20, -30,
  -30, -10, 20, 30, 30, 20, -10, -30,
  -30, -10, 30, 40, 40, 30, -10, -30,
  -30, -10, 30, 40, 40, 30, -10, -30,
  -30, -10, 20, 30, 30, 20, -10, -30,
  -30, -30, 0, 0, 0, 0, -30, -30,
  -50, -30, -30, -30, -30, -30, -30, -50,
];

const _middleTables = [
  <int>[],
  _pawnTable,
  _knightTable,
  _bishopTable,
  _rookTable,
  _queenTable,
  _kingTable,
];
const _endTables = [
  <int>[],
  _pawnEndTable,
  _knightTable,
  _bishopTable,
  _rookTable,
  _queenTable,
  _kingEndTable,
];

// How much each piece counts towards "middlegame-ness" (24 = all pieces).
const _phaseWeight = [0, 0, 1, 1, 2, 4, 0];

/// Score of [p] for the side to move.
int evaluate(Position p) {
  final board = p.board;
  // Index 0 = White, 1 = Black, kept in plain locals for speed.
  var middleW = 0, middleB = 0, endW = 0, endB = 0;
  var bishopsW = 0, bishopsB = 0, materialW = 0, materialB = 0;
  var phase = 0;
  var pawnsLeft = 0;

  for (var sq = 0; sq < 128; sq++) {
    if ((sq & 0x88) != 0) {
      sq += 7;
      continue;
    }
    final piece = board[sq];
    if (piece == 0) continue;
    final type = typeOf(piece);
    final value = pieceValue[type];
    phase += _phaseWeight[type];
    if (type == pawn) pawnsLeft++;
    if (colourOf(piece) == white) {
      final index = (sq >> 4) * 8 + (sq & 7);
      middleW += value + _middleTables[type][index];
      endW += value + _endTables[type][index];
      materialW += value;
      if (type == bishop) bishopsW++;
    } else {
      // Black reads the White-side table upside down.
      final index = (7 - (sq >> 4)) * 8 + (sq & 7);
      middleB += value + _middleTables[type][index];
      endB += value + _endTables[type][index];
      materialB += value;
      if (type == bishop) bishopsB++;
    }
  }

  var mg = middleW - middleB;
  var eg = endW - endB;
  if (bishopsW >= 2) {
    mg += 30;
    eg += 50;
  }
  if (bishopsB >= 2) {
    mg -= 30;
    eg -= 50;
  }
  final clamped = phase > 24 ? 24 : phase;
  var score = (mg * clamped + eg * (24 - clamped)) ~/ 24;

  // "Mop-up": with a big lead and few pieces left, push the losing king to
  // the edge and bring our king closer, so the engine can actually deliver
  // mate with e.g. king + rook against king.
  final lead = materialW - materialB;
  if (phase <= 8 && lead.abs() >= 400) {
    final winner = lead > 0 ? white : black;
    final loserKing = p.kingSquare[winner ^ 1],
        winnerKing = p.kingSquare[winner];
    final file = loserKing & 7, row = loserKing >> 4;
    final fromCentre =
        (file < 4 ? 3 - file : file - 4) + (row < 4 ? 3 - row : row - 4);
    final kingsApart =
        ((loserKing & 7) - (winnerKing & 7)).abs() +
        ((loserKing >> 4) - (winnerKing >> 4)).abs();
    final bonus = 10 * fromCentre + 4 * (14 - kingsApart);
    score += winner == white ? bonus : -bonus;
  }

  // Without pawns, being a minor piece up is usually not enough to win.
  if (pawnsLeft == 0 && lead.abs() < 400) score ~/= 4;

  return p.side == white ? score : -score;
}
