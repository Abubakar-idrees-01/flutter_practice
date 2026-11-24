import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import '../ui/kit.dart';
import 'piece_view.dart';

/// Asks which piece a pawn becomes. Returns null if the player backs out.
Future<PieceKind?> showPromotionPicker(BuildContext context, Side side) {
  const choices = [
    PieceKind.queen,
    PieceKind.rook,
    PieceKind.bishop,
    PieceKind.knight,
  ];
  final settings = SettingsScope.of(context);
  return showDialog<PieceKind>(
    context: context,
    builder: (context) => GameDialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Promote pawn to', textAlign: TextAlign.center, style: AppText.display(22)),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final kind in choices)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Pressable(
                    onTap: () => Navigator.of(context).pop(kind),
                    scale: 0.92,
                    semanticLabel: kind.name,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color.lerp(settings.boardTheme.light, Colors.white, 0.3)!, settings.boardTheme.light],
                        ),
                        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 10, offset: Offset(0, 4))],
                      ),
                      child: pieceView(kind, side, 52, settings.pieceStyle),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
