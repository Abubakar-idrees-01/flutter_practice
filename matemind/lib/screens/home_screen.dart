import 'package:flutter/material.dart';

import '../board/piece_view.dart';
import '../game/bots.dart';
import '../game/chess_game.dart';
import '../game/game_history.dart';
import '../openings/openings.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import 'bot_select_screen.dart';
import 'game_screen.dart';
import 'online/online_screen.dart';
import 'pass_and_play_setup.dart';
import 'puzzles_screen.dart';
import 'review_screen.dart';
import 'settings_screen.dart';
import 'train_screen.dart';

/// The lobby: your next opponent, the other ways to play, your last game.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

    return Scaffold(
      body: GameBackdrop(
        glow: AppColors.bots,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: settings.history,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                _TopBar(onSettings: () => open(const SettingsScreen())),
                const SizedBox(height: 18),
                _NextOpponent(
                  bot: bots.firstWhere((b) => b.name == settings.lastBot, orElse: () => bots[2]),
                  onPlay: (bot) {
                    settings.lastBot = bot.name;
                    open(GameScreen(bot: bot, timeControl: settings.botClock));
                  },
                  onChoose: () => open(const BotSelectScreen()),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _ModeTile(
                        title: 'Play Online',
                        line: 'Friends, live & rated',
                        color: AppColors.online,
                        art: const PieceArt(kind: PieceKind.king, size: 92, glow: AppColors.online),
                        onTap: () => open(const OnlineScreen()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ModeTile(
                        title: 'Pass & Play',
                        line: 'Two players, one phone',
                        color: AppColors.pass,
                        art: const _PawnPair(),
                        onTap: () => showPassAndPlaySetup(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ModeTile(
                        title: 'Puzzles',
                        figure: '${settings.puzzleRating}',
                        line: 'Your puzzle rating',
                        color: AppColors.train,
                        art: const PieceArt(kind: PieceKind.knight, size: 88, glow: AppColors.train),
                        onTap: () => open(const PuzzlesScreen()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ModeTile(
                        title: 'Train',
                        figure: '${settings.learnedOpenings.length}/${openings.length}',
                        line: 'Openings learned',
                        color: AppColors.gold,
                        art: const PieceArt(kind: PieceKind.bishop, size: 88, glow: AppColors.gold),
                        onTap: () => open(const TrainScreen()),
                      ),
                    ),
                  ],
                ),
                if (settings.history.games.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  Eyebrow(
                    'Last game',
                    trailing: GestureDetector(
                      onTap: () => open(const TrainScreen()),
                      child: Text('All games', style: AppText.eyebrow.copyWith(color: AppColors.gold)),
                    ),
                  ),
                  _LastGame(
                    record: settings.history.games.first,
                    onTap: () => open(ReviewScreen(record: settings.history.games.first)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _Mark(),
        const SizedBox(width: 10),
        Text('MateMind', style: AppText.display(26, weight: FontWeight.w900)),
        const Spacer(),
        GameIconButton(icon: Icons.settings_rounded, tooltip: 'Settings', onPressed: onSettings),
      ],
    );
  }
}

/// The app's mark: a brass knight on an ink tile.
class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.goldSoft, AppColors.gold, AppColors.goldDeep],
        ),
        boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 14)],
      ),
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 5),
      child: pieceView(PieceKind.knight, Side.black, 30, PieceStyle.classic),
    );
  }
}

/// The big card: the bot you play next, with a Play button.
class _NextOpponent extends StatelessWidget {
  const _NextOpponent({required this.bot, required this.onPlay, required this.onChoose});

  final Bot bot;
  final ValueChanged<Bot> onPlay;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final deep = bot.colors.last;
    return Panel(
      padding: EdgeInsets.zero,
      radius: 24,
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color.lerp(deep, AppColors.surface, 0.35)!, AppColors.surface],
        stops: const [0, 0.75],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -26,
              top: -6,
              child: PieceArt(kind: bot.piece, size: 190, glow: bot.colors.first),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: onChoose,
                    child: Text('Play vs Computer', style: AppText.title.copyWith(fontSize: 13.5, color: bot.colors.first)),
                  ),
                  const SizedBox(height: 10),
                  Text(bot.name, style: AppText.display(44, weight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Tag(bot.level, color: bot.colors.first),
                      const SizedBox(width: 8),
                      Text('~${bot.rating}', style: AppText.numbers(14, color: AppColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 190,
                    child: Text(bot.tagline, style: AppText.body.copyWith(color: AppColors.text.withValues(alpha: 0.75))),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: GameButton(
                          label: 'Play ${bot.name}',
                          icon: Icons.play_arrow_rounded,
                          onPressed: () => onPlay(bot),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GameButton(
                        label: 'Change',
                        style: GameButtonStyle.secondary,
                        expand: false,
                        onPressed: onChoose,
                      ),
                    ],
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

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.title,
    required this.line,
    required this.color,
    required this.art,
    required this.onTap,
    this.figure,
  });

  final String title;
  final String line;
  final Color color;
  final Widget art;
  final VoidCallback onTap;

  /// A big number shown under the title (a rating, a count).
  final String? figure;

  @override
  Widget build(BuildContext context) {
    return Panel(
      onTap: onTap,
      padding: EdgeInsets.zero,
      gradient: LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        colors: [Color.lerp(color, AppColors.surface, 0.78)!, AppColors.surface],
        stops: const [0, 0.7],
      ),
      child: SizedBox(
        height: 164,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned(right: -14, bottom: -10, child: art),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 3,
                child: ColoredBox(color: color.withValues(alpha: 0.9)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.display(20)),
                    const Spacer(),
                    if (figure case final figure?)
                      Text(figure, style: AppText.numbers(24, color: color)),
                    SizedBox(
                      width: 92,
                      child: Text(
                        line,
                        style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A white and a black pawn facing off.
class _PawnPair extends StatelessWidget {
  const _PawnPair();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 96,
      height: 84,
      child: Stack(
        children: [
          Positioned(left: 0, bottom: 0, child: PieceArt(kind: PieceKind.pawn, size: 64, glow: AppColors.pass)),
          Positioned(
            right: 0,
            bottom: 0,
            child: PieceArt(kind: PieceKind.pawn, size: 64, side: Side.black),
          ),
        ],
      ),
    );
  }
}

class _LastGame extends StatelessWidget {
  const _LastGame({required this.record, required this.onTap});

  final GameRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final result = record.resultForYou;
    final color = switch (result) {
      'Won' => AppColors.success,
      'Lost' => AppColors.danger,
      _ => AppColors.textMuted,
    };
    final opponent = record.you == null
        ? '${record.white} vs ${record.black}'
        : 'vs ${record.nameOf(record.you!.opponent)}';
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(record.score, style: AppText.numbers(15, color: color)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(opponent, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title),
                const SizedBox(height: 2),
                Text(
                  '$result · ${record.reason.label}',
                  style: AppText.body.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          Text('Review', style: AppText.title.copyWith(color: AppColors.gold, fontSize: 14)),
          const Icon(Icons.chevron_right_rounded, color: AppColors.gold),
        ],
      ),
    );
  }
}
