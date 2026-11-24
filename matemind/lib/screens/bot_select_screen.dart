import 'dart:math';

import 'package:flutter/material.dart';

import '../game/bots.dart';
import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import 'game_screen.dart';
import 'widgets/time_control_picker.dart';

enum _ColourChoice { white, random, black }

/// Pick a computer opponent, a colour and a clock.
class BotSelectScreen extends StatefulWidget {
  const BotSelectScreen({super.key});

  @override
  State<BotSelectScreen> createState() => _BotSelectScreenState();
}

class _BotSelectScreenState extends State<BotSelectScreen> {
  Bot? _picked;
  _ColourChoice _colour = _ColourChoice.white;

  Bot _bot(AppSettings settings) =>
      _picked ?? bots.firstWhere((b) => b.name == settings.lastBot, orElse: () => bots[2]);

  void _play(Bot bot) {
    final side = switch (_colour) {
      _ColourChoice.white => Side.white,
      _ColourChoice.black => Side.black,
      _ColourChoice.random => Random().nextBool() ? Side.white : Side.black,
    };
    final settings = SettingsScope.of(context);
    final clock = settings.botClock;
    settings.lastBot = bot.name;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(bot: bot, humanSide: side, timeControl: clock),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final bot = _bot(settings);
    return GameScaffold(
      title: 'Play vs Computer',
      glow: bot.colors.last,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          _Showcase(bot: bot),
          const SizedBox(height: 14),
          _BotStrip(selected: bot, onPick: (b) => setState(() => _picked = b)),
          const SizedBox(height: 24),
          const Eyebrow('Play as'),
          PillSelector<_ColourChoice>(
            options: _ColourChoice.values,
            value: _colour,
            onChanged: (c) => setState(() => _colour = c),
            label: (c) => switch (c) {
              _ColourChoice.white => 'White',
              _ColourChoice.random => 'Random',
              _ColourChoice.black => 'Black',
            },
          ),
          const SizedBox(height: 20),
          const Eyebrow('Clock'),
          TimeControlPicker(value: settings.botClock, onChanged: (t) => settings.botClock = t),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: GameButton(
          label: 'Play ${bot.name}',
          icon: Icons.play_arrow_rounded,
          onPressed: () => _play(bot),
        ),
      ),
    );
  }
}

/// The chosen bot, large: their piece in their light, name, level, strength.
class _Showcase extends StatelessWidget {
  const _Showcase({required this.bot});

  final Bot bot;

  @override
  Widget build(BuildContext context) {
    final level = bots.indexOf(bot) + 1;
    return SizedBox(
      height: 200,
      child: Stack(
        children: [
          Positioned(
            right: -10,
            top: 0,
            bottom: 0,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0.15, 0), end: Offset.zero).animate(a),
                  child: child,
                ),
              ),
              child: PieceArt(key: ValueKey(bot.name), kind: bot.piece, size: 196, glow: bot.colors.first),
            ),
          ),
          Positioned(
            left: 4,
            top: 12,
            right: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(bot.level.toUpperCase(), style: AppText.eyebrow.copyWith(color: bot.colors.first)),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(bot.name, style: AppText.display(46, weight: FontWeight.w900)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 1; i <= bots.length; i++)
                      Container(
                        width: 18,
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: i <= level ? bot.colors.first : AppColors.surfaceTop,
                        ),
                      ),
                    const SizedBox(width: 6),
                    Text('~${bot.rating}', style: AppText.numbers(13.5, color: AppColors.textMuted)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  bot.tagline,
                  style: AppText.body.copyWith(color: AppColors.text.withValues(alpha: 0.78)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// All bots as portraits in a row, weakest first.
class _BotStrip extends StatelessWidget {
  const _BotStrip({required this.selected, required this.onPick});

  final Bot selected;
  final ValueChanged<Bot> onPick;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      child: Row(
        children: [
          for (final bot in bots)
            Expanded(
              child: Pressable(
                onTap: () => onPick(bot),
                semanticLabel: '${bot.name}, ${bot.level}',
                child: Column(
                  children: [
                    AnimatedScale(
                      scale: bot == selected ? 1.08 : 1,
                      duration: const Duration(milliseconds: 180),
                      child: BotAvatar(bot: bot, size: 52, ring: bot == selected ? AppColors.gold : null),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      bot.name,
                      style: AppText.title.copyWith(
                        fontSize: 13.5,
                        color: bot == selected ? AppColors.text : AppColors.textMuted,
                      ),
                    ),
                    Text(
                      '${bot.rating}',
                      style: AppText.numbers(11.5, color: AppColors.textFaint, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
