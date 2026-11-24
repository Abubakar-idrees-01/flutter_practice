import 'package:flutter/material.dart';

import '../openings/openings.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'bot_select_screen.dart';
import 'my_games_screen.dart';
import 'openings_screen.dart';
import 'puzzles_screen.dart';

/// Everything for getting better: puzzles, openings, reviews and the coach.
class TrainScreen extends StatelessWidget {
  const TrainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    return Scaffold(
      appBar: AppBar(title: const Text('Train')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: settings.history,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _TrainCard(
                icon: Icons.extension_rounded,
                title: 'Puzzles',
                subtitle:
                    'Rating ${settings.puzzleRating} · find the winning moves',
                onTap: () => open(const PuzzlesScreen()),
              ),
              _TrainCard(
                icon: Icons.menu_book_rounded,
                title: 'Openings',
                subtitle:
                    '${settings.learnedOpenings.length} of ${openings.length} learned · learn the main lines',
                onTap: () => open(const OpeningsScreen()),
              ),
              _TrainCard(
                icon: Icons.insights_rounded,
                title: 'My games',
                subtitle:
                    '${settings.history.games.length} saved · review them with the coach',
                onTap: () => open(const MyGamesScreen()),
              ),
              _TrainCard(
                icon: Icons.school_rounded,
                title: 'Play with the coach',
                subtitle: 'A game against a bot with tips after every move',
                onTap: () {
                  settings.coachTips = true;
                  open(const BotSelectScreen());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrainCard extends StatelessWidget {
  const _TrainCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: AppColors.gold, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
