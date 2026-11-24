import 'package:chess_vectors_flutter/chess_vectors_flutter.dart';
import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../settings/settings.dart';

/// Draws one chess piece at [size] × [size] in the given [style].
Widget pieceView(
  PieceKind kind,
  Side side,
  double size, [
  PieceStyle style = PieceStyle.classic,
]) {
  if (side == Side.white) {
    final fill = style.whiteFill;
    final stroke = style.whiteStroke;
    return switch (kind) {
      PieceKind.pawn => WhitePawn(
        size: size,
        fillColor: fill,
        strokeColor: stroke,
      ),
      PieceKind.knight => WhiteKnight(
        size: size,
        fillColor: fill,
        strokeColor: stroke,
      ),
      PieceKind.bishop => WhiteBishop(
        size: size,
        fillColor: fill,
        strokeColor: stroke,
      ),
      PieceKind.rook => WhiteRook(
        size: size,
        fillColor: fill,
        strokeColor: stroke,
      ),
      PieceKind.queen => WhiteQueen(
        size: size,
        fillColor: fill,
        strokeColor: stroke,
      ),
      PieceKind.king => WhiteKing(
        size: size,
        fillColor: fill,
        strokeColor: stroke,
      ),
    };
  }
  final fill = style.blackFill;
  final stroke = style.blackStroke;
  final detail = style.blackDetail;
  return switch (kind) {
    PieceKind.pawn => BlackPawn(
      size: size,
      fillColor: fill,
      strokeColor: stroke,
    ),
    PieceKind.knight => BlackKnight(
      size: size,
      fillColor: fill,
      strokeColor: stroke,
      decorationColor: detail,
    ),
    PieceKind.bishop => BlackBishop(
      size: size,
      fillColor: fill,
      strokeColor: stroke,
      decorationColor: detail,
    ),
    PieceKind.rook => BlackRook(
      size: size,
      fillColor: fill,
      strokeColor: stroke,
      decorationColor: detail,
    ),
    PieceKind.queen => BlackQueen(
      size: size,
      fillColor: fill,
      strokeColor: stroke,
      decorationColor: detail,
    ),
    PieceKind.king => BlackKing(
      size: size,
      fillColor: fill,
      strokeColor: stroke,
      decorationColor: detail,
    ),
  };
}
