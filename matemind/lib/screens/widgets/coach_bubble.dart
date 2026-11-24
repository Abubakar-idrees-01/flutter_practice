import 'package:flutter/material.dart';

import '../../coach/coach.dart';
import '../../theme/app_theme.dart';
import '../../ui/kit.dart';
import 'player_bar.dart';

/// The coach's comment on the last move: a verdict, a short reason, and for
/// weaker moves a chance to try again.
class CoachBubble extends StatelessWidget {
  const CoachBubble({
    super.key,
    required this.note,
    required this.busyWith,
    this.who,
    this.onTryAgain,
    this.onShowBest,
  });

  /// The finished comment, or null while the coach is still thinking.
  final CoachNote? note;

  /// The move being looked at (SAN), shown while [note] is null.
  final String? busyWith;

  /// "White" / "Black" in Pass & Play; null when it is always "you".
  final String? who;
  final VoidCallback? onTryAgain;
  final VoidCallback? onShowBest;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SizeTransition(
          sizeFactor: animation,
          alignment: Alignment.topCenter,
          child: child,
        ),
      ),
      child: note == null
          ? (busyWith == null ? const SizedBox(key: ValueKey('none')) : _busy())
          : _note(note),
    );
  }

  Widget _busy() {
    return Container(
      key: const ValueKey('busy'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: _box(AppColors.outline),
      child: Row(
        children: [
          const ThinkingDots(),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Coach is looking at $busyWith…',
              style: AppText.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _note(CoachNote note) {
    final q = note.quality;
    return Container(
      key: ValueKey('note-${note.played}-${q.name}'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      decoration: _box(q.color.withValues(alpha: 0.55)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: q.color.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(q.icon, color: q.color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          if (who != null)
                            TextSpan(
                              text: '$who · ',
                              style: const TextStyle(color: AppColors.textMuted),
                            ),
                          TextSpan(
                            text: '${note.playedSan}${q.symbol} ',
                            style: const TextStyle(color: AppColors.text),
                          ),
                          TextSpan(text: q.label, style: TextStyle(color: q.color)),
                        ],
                      ),
                      style: const TextStyle(fontFamily: appFont, fontSize: 15.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      note.message,
                      style: AppText.body.copyWith(color: AppColors.text.withValues(alpha: 0.88), height: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E121B),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  scoreText(note.scoreAfter),
                  style: AppText.numbers(12.5, color: AppColors.textMuted),
                ),
              ),
            ],
          ),
          if (q.isBad && (onTryAgain != null || onShowBest != null))
            Padding(
              padding: const EdgeInsets.only(left: 46, top: 10, bottom: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onTryAgain != null)
                    GameButton(
                      label: 'Try again',
                      icon: Icons.replay_rounded,
                      height: 36,
                      expand: false,
                      onPressed: onTryAgain,
                    ),
                  if (onShowBest != null)
                    GameButton(
                      label: 'Show me',
                      icon: Icons.visibility_rounded,
                      style: GameButtonStyle.secondary,
                      height: 36,
                      expand: false,
                      onPressed: onShowBest,
                    ),
                ],
              ),
            )
          else
            const SizedBox(height: 4),
        ],
      ),
    );
  }

  static BoxDecoration _box(Color border) => BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [border == AppColors.outline ? AppColors.surface : border.withValues(alpha: 0.12), AppColors.surface],
          stops: const [0, 0.55],
        ),
        border: Border.all(color: border),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 5))],
      );
}
