import 'package:flutter/material.dart';

import '../../game/chess_clock.dart';
import '../../game/chess_game.dart';
import '../../theme/app_theme.dart';

/// One side's time, e.g. "4:59": an ivory block while it runs, sunk into the
/// table while it waits, red when time is short.
class ClockPill extends StatelessWidget {
  const ClockPill({super.key, required this.clock, required this.side});

  final ChessClock clock;
  final Side side;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: clock,
      builder: (context, _) {
        final left = clock.timeLeft(side);
        final running = clock.running == side;
        final low = left < clock.lowTime;
        final Color fg;
        final Color bg;
        if (low) {
          fg = running ? Colors.white : AppColors.danger;
          bg = running ? AppColors.danger : AppColors.danger.withValues(alpha: 0.12);
        } else if (running) {
          fg = AppColors.ink;
          bg = AppColors.text;
        } else {
          fg = AppColors.textMuted;
          bg = const Color(0xFF0E121B);
        }
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 92,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: running ? Colors.transparent : AppColors.outline),
            boxShadow: running
                ? [BoxShadow(color: bg.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 4))]
                : null,
          ),
          child: Text(formatClock(left), style: AppText.numbers(21, color: fg)),
        );
      },
    );
  }
}
