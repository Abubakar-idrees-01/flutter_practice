import 'package:flutter/material.dart';

import '../../board/piece_view.dart';
import '../../game/chess_clock.dart';
import '../../game/chess_game.dart';
import '../../settings/settings.dart';
import '../../theme/app_theme.dart';
import '../../ui/art.dart';
import '../../ui/kit.dart';
import 'clock_pill.dart';
import 'speech_bubble.dart';

/// One side of the table: portrait, name, captured pieces and clock.
/// Whose turn it is shows as a brass ring round the portrait and a lit clock.
class PlayerBar extends StatelessWidget {
  const PlayerBar({
    super.key,
    required this.game,
    required this.side,
    required this.name,
    this.subtitle,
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

  /// Small line after the name: a level or a rating.
  final String? subtitle;

  /// Replaces the default portrait (e.g. a bot's). Built with the ring
  /// colour so it can show whose turn it is.
  final Widget Function(Color? ring)? avatar;

  /// Shows animated dots while a bot works out its move.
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
    final settings = SettingsScope.of(context);
    final ring = inCheck
        ? AppColors.danger
        : toMove
        ? AppColors.gold
        : null;

    return SpeechAnchor(
      message: message,
      below: bubbleBelow,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            avatar?.call(ring) ?? SidePortrait(side: side, ring: ring),
            const SizedBox(width: 12),
            Expanded(child: _nameAndCaptures(toMove, inCheck, settings)),
            if (onReact != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GameIconButton(
                  icon: Icons.add_reaction_outlined,
                  tooltip: 'React',
                  size: 38,
                  onPressed: onReact,
                ),
              ),
            if (clock case final clock?) ClockPill(clock: clock, side: side),
          ],
        ),
      ),
    );
  }

  Widget _nameAndCaptures(bool toMove, bool inCheck, AppSettings settings) {
    final captured = game.capturedBy(side);
    final lead = game.materialLead(side);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.title.copyWith(
                  color: toMove || game.isOver
                      ? AppColors.text
                      : AppColors.text.withValues(alpha: 0.72),
                ),
              ),
            ),
            if (subtitle case final subtitle?) ...[
              const SizedBox(width: 6),
              Text(
                subtitle,
                style: AppText.numbers(
                  13,
                  color: AppColors.textMuted,
                  weight: FontWeight.w600,
                ),
              ),
            ],
            if (thinking) ...[
              const SizedBox(width: 8),
              const ThinkingDots(),
            ] else if (inCheck) ...[
              const SizedBox(width: 8),
              const Tag('Check', color: AppColors.danger, filled: true),
            ],
          ],
        ),
        if (captured.isNotEmpty) ...[
          const SizedBox(height: 3),
          SizedBox(
            height: 18,
            child: Row(
              children: [
                for (final kind in captured)
                  Align(
                    widthFactor: 0.6, // overlap like a small stack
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
                    style: AppText.numbers(12.5, color: AppColors.textMuted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Three dots that rise in turn: "thinking".
class ThinkingDots extends StatefulWidget {
  const ThinkingDots({super.key, this.color = AppColors.gold});

  final Color color;

  @override
  State<ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<ThinkingDots>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Thinking',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Builder(
                builder: (context) {
                  final t = ((_c.value - i * 0.18) % 1.0);
                  final lift = t < 0.5
                      ? (t < 0.25 ? t / 0.25 : (0.5 - t) / 0.25)
                      : 0.0;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    width: 6,
                    height: 6,
                    transform: Matrix4.translationValues(0, -3 * lift, 0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withValues(alpha: 0.45 + 0.55 * lift),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
