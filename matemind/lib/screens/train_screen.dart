import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../openings/openings.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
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
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    return GameScaffold(
      title: 'Train',
      glow: AppColors.gold,
      body: ListenableBuilder(
        listenable: settings.history,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          children: [
            _TrainRow(
              title: 'Puzzles',
              line: 'Find the winning moves',
              figure: '${settings.puzzleRating}',
              figureLabel: 'rating',
              color: AppColors.train,
              piece: PieceKind.knight,
              onTap: () => open(const PuzzlesScreen()),
            ),
            _TrainRow(
              title: 'Openings',
              line: 'Learn the main lines',
              figure: '${settings.learnedOpenings.length}/${openings.length}',
              figureLabel: 'learned',
              color: AppColors.gold,
              piece: PieceKind.bishop,
              onTap: () => open(const OpeningsScreen()),
            ),
            _TrainRow(
              title: 'My games',
              line: 'Review them with the coach',
              figure: '${settings.history.games.length}',
              figureLabel: 'saved',
              color: AppColors.pass,
              piece: PieceKind.rook,
              onTap: () => open(const MyGamesScreen()),
            ),
            _TrainRow(
              title: 'Play with the coach',
              line: 'A bot game with tips after every move',
              color: AppColors.bots,
              piece: PieceKind.queen,
              onTap: () {
                settings.coachTips = true;
                open(const BotSelectScreen());
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TrainRow extends StatelessWidget {
  const _TrainRow({
    required this.title,
    required this.line,
    required this.color,
    required this.piece,
    required this.onTap,
    this.figure,
    this.figureLabel,
  });

  final String title;
  final String line;
  final Color color;
  final PieceKind piece;
  final VoidCallback onTap;
  final String? figure;
  final String? figureLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        onTap: onTap,
        padding: EdgeInsets.zero,
        gradient: LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: [Color.lerp(color, AppColors.surface, 0.75)!, AppColors.surface],
          stops: const [0, 0.6],
        ),
        child: SizedBox(
          height: 112,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                Positioned(right: -8, bottom: -14, child: PieceArt(kind: piece, size: 116, glow: color)),
                Positioned(left: 0, top: 0, bottom: 0, width: 3, child: ColoredBox(color: color)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 110, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppText.display(21)),
                      const SizedBox(height: 4),
                      Text(line, maxLines: 2, style: AppText.body.copyWith(fontSize: 13)),
                      const Spacer(),
                      if (figure case final figure?)
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: figure, style: AppText.numbers(17, color: color)),
                              TextSpan(
                                text: '  ${figureLabel ?? ''}'.toUpperCase(),
                                style: AppText.eyebrow.copyWith(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
