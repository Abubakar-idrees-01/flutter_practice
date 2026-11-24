import 'package:flutter/material.dart';

import '../../board/piece_view.dart';
import '../../game/chess_clock.dart';
import '../../game/chess_game.dart';
import '../../settings/settings.dart';
import '../../theme/app_theme.dart';
import 'clock_pill.dart';
import 'speech_bubble.dart';

/// Name, turn indicator and captured pieces for one side.
class PlayerBar extends StatelessWidget {
  const PlayerBar({
    super.key,
    required this.game,
    required this.side,
    required this.name,
    this.avatar,
    this.thinking = false,
    this.clock,
    this.message,
    this.bubbleBelow = true,
    this.onReact,
  });

  final ChessGame game;
  final Side side;
  final String name;

  /// Replaces the default king picture (e.g. a bot's avatar).
  final Widget? avatar;

  /// Shows "Thinking…" while a bot works out its move.
  final bool thinking;

  /// The game clock, if this game is timed.
  final ChessClock? clock;

  /// Something this player just said (speech bubble), or null.
  final String? message;

  /// The bubble hangs below the bar (top player) or above it (bottom player).
  final bool bubbleBelow;

  /// Shows a reaction button that calls this.
  final VoidCallback? onReact;

  @override
  Widget build(BuildContext context) {
    final toMove = !game.isOver && game.turn == side;
    final inCheck = toMove && game.inCheck;
    final captured = game.capturedBy(side);
    final lead = game.materialLead(side);
    final settings = SettingsScope.of(context);

    return SpeechAnchor(
      message: message,
      below: bubbleBelow,
      child: _bar(toMove, inCheck, captured, lead, settings),
    );
  }

  Widget _bar(bool toMove, bool inCheck, List<PieceKind> captured, int lead, AppSettings settings) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: toMove ? AppColors.surfaceHigh : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: inCheck
              ? AppColors.danger
              : toMove
              ? AppColors.gold.withValues(alpha: 0.7)
              : AppColors.outline,
          width: toMove ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          avatar ??
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: side == Side.white
                      ? settings.boardTheme.light
                      : const Color(0xFF3A3F47),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: pieceView(PieceKind.king, side, 40, settings.pieceStyle),
              ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 18,
                  child: Row(
                    children: [
                      for (final kind in captured)
                        Align(
                          widthFactor: 0.62, // overlap like a small stack
                          child: pieceView(
                            kind,
                            side.opponent,
                            18,
                            settings.pieceStyle,
                          ),
                        ),
                      if (lead > 0) ...[
                        const SizedBox(width: 6),
                        Text(
                          '+$lead',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (thinking)
            const _ThinkingBadge()
          else if (inCheck)
            const _Badge(text: 'Check!', color: AppColors.danger)
          else if (toMove && clock == null)
            const _Badge(text: 'To move', color: AppColors.gold),
          if (clock case final clock?) ...[
            const SizedBox(width: 8),
            ClockPill(clock: clock, side: side),
          ],
          if (onReact != null)
            IconButton(
              tooltip: 'React',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: onReact,
              icon: const Icon(Icons.add_reaction_outlined, color: AppColors.textMuted, size: 22),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ThinkingBadge extends StatelessWidget {
  const _ThinkingBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.gold,
            ),
          ),
          SizedBox(width: 6),
          Text(
            'Thinking…',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.gold,
            ),
          ),
        ],
      ),
    );
  }
}
