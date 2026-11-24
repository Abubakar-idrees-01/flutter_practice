import 'dart:math';

import 'package:flutter/material.dart';

import '../game/bots.dart';
import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';
import 'widgets/time_control_picker.dart';

enum _ColourChoice { white, random, black }

/// Pick a computer opponent and a colour.
class BotSelectScreen extends StatefulWidget {
  const BotSelectScreen({super.key});

  @override
  State<BotSelectScreen> createState() => _BotSelectScreenState();
}

class _BotSelectScreenState extends State<BotSelectScreen> {
  Bot _bot = bots[2];
  _ColourChoice _colour = _ColourChoice.white;

  void _play() {
    final side = switch (_colour) {
      _ColourChoice.white => Side.white,
      _ColourChoice.black => Side.black,
      _ColourChoice.random => Random().nextBool() ? Side.white : Side.black,
    };
    final clock = SettingsScope.of(context).botClock;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(bot: _bot, humanSide: side, timeControl: clock),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Play vs Computer')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  for (final bot in bots)
                    _BotCard(
                      bot: bot,
                      selected: bot == _bot,
                      onTap: () => setState(() => _bot = bot),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Play as',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<_ColourChoice>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: _ColourChoice.white,
                        label: Text('White'),
                      ),
                      ButtonSegment(
                        value: _ColourChoice.random,
                        label: Text('Random'),
                      ),
                      ButtonSegment(
                        value: _ColourChoice.black,
                        label: Text('Black'),
                      ),
                    ],
                    selected: {_colour},
                    onSelectionChanged: (s) =>
                        setState(() => _colour = s.first),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Clock',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  TimeControlPicker(
                    value: settings.botClock,
                    onChanged: (t) => settings.botClock = t,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _play,
                    child: Text('Play ${_bot.name}'),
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

class _BotCard extends StatelessWidget {
  const _BotCard({
    required this.bot,
    required this.selected,
    required this.onTap,
  });

  final Bot bot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: selected ? AppColors.surfaceHigh : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppColors.gold : AppColors.outline,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                BotAvatar(bot: bot, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            bot.name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '${bot.level} · ~${bot.rating}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: bot.colors.first,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        bot.tagline,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle_rounded, color: AppColors.gold),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
