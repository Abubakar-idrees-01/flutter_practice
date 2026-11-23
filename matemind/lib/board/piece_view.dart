import 'package:chess_vectors_flutter/chess_vectors_flutter.dart';
import 'package:flutter/material.dart';

import '../game/chess_game.dart';

/// Draws one chess piece at [size] × [size].
Widget pieceView(PieceKind kind, Side side, double size) {
  final white = side == Side.white;
  return switch (kind) {
    PieceKind.pawn => white ? WhitePawn(size: size) : BlackPawn(size: size),
    PieceKind.knight => white ? WhiteKnight(size: size) : BlackKnight(size: size),
    PieceKind.bishop => white ? WhiteBishop(size: size) : BlackBishop(size: size),
    PieceKind.rook => white ? WhiteRook(size: size) : BlackRook(size: size),
    PieceKind.queen => white ? WhiteQueen(size: size) : BlackQueen(size: size),
    PieceKind.king => white ? WhiteKing(size: size) : BlackKing(size: size),
  };
}
