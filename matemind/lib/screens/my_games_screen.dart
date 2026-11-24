import 'package:flutter/material.dart';

import '../game/game_history.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'review_screen.dart';

/// Finished games, newest first. Tap one to review it with the coach.
class MyGamesScreen extends StatelessWidget {
  const MyGamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = SettingsScope.of(context).history;
    return Scaffold(
      appBar: AppBar(title: const Text('My games')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: history,
          builder: (context, _) {
            final games = history.games;
            if (games.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Finished games show up here so you can review them with the coach.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 15),
                  ),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: games.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _GameTile(record: games[i]),
            );
          },
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.record});

  final GameRecord record;

  @override
  Widget build(BuildContext context) {
    final result = record.resultForYou;
    final color = switch (result) {
      'Won' => AppColors.success,
      'Lost' => AppColors.danger,
      _ => AppColors.textMuted,
    };
    final d = record.playedAt;
    final date = '${d.day}/${d.month}/${d.year}';
    final moves = (record.moves.length + 1) ~/ 2;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => ReviewScreen(record: record)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  record.score,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w800, color: color),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${record.white} vs ${record.black}',
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$result · ${record.reason.label} · $moves moves'
                      '${record.timeControl == null ? '' : ' · ${record.timeControl}'} · $date',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.insights_rounded, color: AppColors.gold),
            ],
          ),
        ),
      ),
    );
  }
}
