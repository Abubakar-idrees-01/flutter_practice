import 'package:flutter/material.dart';

import '../../game/chess_clock.dart';
import '../../game/chess_game.dart';
import '../../theme/app_theme.dart';

/// One side's time, e.g. "4:59". Lit up while running, red when low.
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
          bg = running ? AppColors.danger : AppColors.danger.withValues(alpha: 0.14);
        } else if (running) {
          fg = AppColors.ink;
          bg = AppColors.text;
        } else {
          fg = AppColors.textMuted;
          bg = AppColors.ink;
        }
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minWidth: 84),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: running ? Colors.transparent : AppColors.outline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.timer_outlined, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(
                formatClock(left),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
