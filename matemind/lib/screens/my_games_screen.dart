import 'package:flutter/material.dart';

import '../game/game_history.dart';
import '../settings/settings.dart';
import '../game/bots.dart';
import '../game/chess_game.dart';
import '../theme/app_theme.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import 'review_screen.dart';

/// Finished games, newest first. Tap one to review it with the coach.
class MyGamesScreen extends StatelessWidget {
  const MyGamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = SettingsScope.of(context).history;
    return GameScaffold(
      title: 'My games',
      glow: AppColors.pass,
      body: ListenableBuilder(
        listenable: history,
        builder: (context, _) {
          final games = history.games;
          if (games.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PieceArt(kind: PieceKind.rook, size: 110, glow: AppColors.pass),
                    const SizedBox(height: 16),
                    Text('No games yet', style: AppText.display(22)),
                    const SizedBox(height: 6),
                    Text(
                      'Finished games show up here so you can review them with the coach.',
                      textAlign: TextAlign.center,
                      style: AppText.body,
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: games.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _GameTile(record: games[i]),
          );
        },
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
    final you = record.you;
    final opponentName = you == null ? null : record.nameOf(you.opponent);
    final bot = bots.where((b) => b.name == opponentName).firstOrNull;
    return Panel(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ReviewScreen(record: record)),
      ),
      child: Row(
        children: [
          if (bot != null)
            BotAvatar(bot: bot, size: 44)
          else
            SidePortrait(side: you?.opponent ?? Side.white, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  you == null ? '${record.white} vs ${record.black}' : 'vs $opponentName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  '${record.reason.label} · $moves moves'
                  '${record.timeControl == null ? '' : ' · ${record.timeControl}'} · $date',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(record.score, style: AppText.numbers(14, color: color)),
                Text(
                  result.length > 4 ? 'P&P' : result.toUpperCase(),
                  style: AppText.eyebrow.copyWith(fontSize: 8.5, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
