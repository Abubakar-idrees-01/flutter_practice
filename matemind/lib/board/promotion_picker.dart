import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../theme/app_theme.dart';
import 'piece_view.dart';

/// Asks which piece a pawn becomes. Returns null if the player backs out.
Future<PieceKind?> showPromotionPicker(BuildContext context, Side side) {
  const choices = [PieceKind.queen, PieceKind.rook, PieceKind.bishop, PieceKind.knight];
  return showDialog<PieceKind>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Promote pawn to', textAlign: TextAlign.center),
      contentPadding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      content: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final kind in choices)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Material(
                color: AppColors.boardLight,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(context).pop(kind),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: pieceView(kind, side, 48),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
