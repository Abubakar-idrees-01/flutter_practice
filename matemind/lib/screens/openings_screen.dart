import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../openings/openings.dart';
import '../settings/settings.dart';
import '../board/mini_board.dart';
import '../theme/app_theme.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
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
          const SizedBox(height: 22),
          Row(
            children: [
              SidePortrait(side: side, size: 26),
              const SizedBox(width: 10),
              Expanded(child: Eyebrow('Play as ${side.label}')),
            ],
          ),
          const SizedBox(height: 4),
          for (final o in list) _OpeningCard(opening: o, learned: learned.contains(o.name)),
        ],
      );
    }

    final progress = openings.isEmpty ? 0.0 : learned.length / openings.length;
    return GameScaffold(
      title: 'Openings',
      glow: AppColors.gold,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        children: [
          Panel(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${learned.length}', style: AppText.display(40, color: AppColors.gold, weight: FontWeight.w900)),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6, left: 4),
                      child: Text('/ ${openings.length} learned', style: AppText.title.copyWith(color: AppColors.textMuted)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: const Color(0xFF0E121B),
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Learn the main lines. The coach plays the other side and the bots use the same book.',
                  style: AppText.body.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
          section(Side.white),
          section(Side.black),
        ],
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
      child: Panel(
        radius: 18,
        padding: const EdgeInsets.all(12),
        borderColor: learned ? AppColors.success.withValues(alpha: 0.45) : null,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => OpeningTrainerScreen(opening: opening)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MiniBoard.afterMoves(
              opening.moves.take(6).toList(),
              size: 76,
              flipped: opening.side == Side.black,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(opening.name, style: AppText.display(18))),
                      if (learned) const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    openingPreview(opening),
                    style: AppText.numbers(12.5, color: AppColors.goldSoft, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    opening.idea,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(fontSize: 12.5, height: 1.35),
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
