import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../openings/openings.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'opening_trainer_screen.dart';

/// The list of openings to learn, for White and for Black.
class OpeningsScreen extends StatelessWidget {
  const OpeningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final learned = SettingsScope.of(context).learnedOpenings;
    Widget section(Side side) {
      final list = openings.where((o) => o.side == side).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
            child: Text(
              'PLAY AS ${side.label.toUpperCase()}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppColors.textMuted,
              ),
            ),
          ),
          for (final o in list) _OpeningCard(opening: o, learned: learned.contains(o.name)),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Openings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              '${learned.length} of ${openings.length} learned',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            section(Side.white),
            section(Side.black),
          ],
        ),
      ),
    );
  }
}

/// "1. e4 c5 2. Nf3 d6 …" for the first few moves of a line.
String openingPreview(Opening o, {int plies = 6}) {
  final g = ChessGame();
  final parts = <String>[];
  for (var i = 0; i < o.moves.length && i < plies; i++) {
    g.playUci(o.moves[i]);
    final san = g.moves.last.san;
    parts.add(i.isEven ? '${i ~/ 2 + 1}. $san' : san);
  }
  g.dispose();
  return '${parts.join(' ')}${o.moves.length > plies ? ' …' : ''}';
}

class _OpeningCard extends StatelessWidget {
  const _OpeningCard({required this.opening, required this.learned});

  final Opening opening;
  final bool learned;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => OpeningTrainerScreen(opening: opening)),
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: learned ? AppColors.success.withValues(alpha: 0.6) : AppColors.outline),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opening.name,
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        openingPreview(opening),
                        style: const TextStyle(fontSize: 13, color: AppColors.goldSoft),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        opening.idea,
                        style: const TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  learned ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
                  color: learned ? AppColors.success : AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
