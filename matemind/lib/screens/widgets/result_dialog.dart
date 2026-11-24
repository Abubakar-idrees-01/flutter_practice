import 'package:flutter/material.dart';

import '../../game/chess_game.dart';
import '../../theme/app_theme.dart';
import '../../ui/art.dart';
import '../../ui/kit.dart';

enum ResultMood { win, loss, draw, neutral }

/// The end-of-game card: a lit piece, the result in big type, the reason,
/// optional last words and rating change, then Rematch / Review / Board.
class ResultDialog extends StatelessWidget {
  const ResultDialog({
    super.key,
    required this.title,
    required this.reason,
    required this.mood,
    this.portrait,
    this.quote,
    this.extra,
    required this.onRematch,
    this.onReview,
  });

  final String title;
  final String reason;
  final ResultMood mood;

  /// Who is speaking the [quote].
  final Widget? portrait;
  final String? quote;

  /// Extra line under the reason (e.g. the rating change).
  final Widget? extra;

  final VoidCallback onRematch;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final (Color color, PieceKind piece, Side side, String eyebrow) = switch (mood) {
      ResultMood.win => (AppColors.gold, PieceKind.king, Side.white, 'Victory'),
      ResultMood.loss => (AppColors.danger, PieceKind.king, Side.black, 'Defeat'),
      ResultMood.draw => (AppColors.textMuted, PieceKind.queen, Side.white, 'Draw'),
      ResultMood.neutral => (AppColors.textMuted, PieceKind.king, Side.white, 'Game over'),
    };
    final words = quote;
    return GameDialog(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Stage: the piece in a pool of light.
            Container(
              height: 150,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, 0.6),
                  radius: 0.9,
                  colors: [color.withValues(alpha: 0.32), color.withValues(alpha: 0)],
                ),
              ),
              alignment: Alignment.bottomCenter,
              child: Transform.rotate(
                angle: mood == ResultMood.loss ? 0.5 : 0,
                origin: const Offset(0, 40),
                child: PieceArt(kind: piece, side: side, size: 124),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    eyebrow.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: AppText.eyebrow.copyWith(color: color == AppColors.textMuted ? AppColors.textMuted : color),
                  ),
                  const SizedBox(height: 6),
                  Text(title, textAlign: TextAlign.center, style: AppText.display(32, weight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text(reason, textAlign: TextAlign.center, style: AppText.body.copyWith(fontSize: 15)),
                  if (extra case final extra?) ...[const SizedBox(height: 12), Center(child: extra)],
                  if (words != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          ?portrait,
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '“$words”',
                              style: const TextStyle(
                                fontFamily: displayFont,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                fontStyle: FontStyle.italic,
                                color: AppColors.text,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  GameButton(
                    label: 'Rematch',
                    icon: Icons.replay_rounded,
                    onPressed: () {
                      Navigator.of(context).pop();
                      onRematch();
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (onReview != null) ...[
                        Expanded(
                          child: GameButton(
                            label: 'Review',
                            icon: Icons.insights_rounded,
                            style: GameButtonStyle.secondary,
                            height: 48,
                            onPressed: () {
                              Navigator.of(context).pop();
                              onReview!();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: GameButton(
                          label: 'View board',
                          style: GameButtonStyle.secondary,
                          height: 48,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
