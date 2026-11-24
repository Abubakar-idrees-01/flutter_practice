import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import 'game_screen.dart';
import 'widgets/time_control_picker.dart';

/// A bottom sheet to choose a clock, then start a Pass & Play game.
Future<void> showPassAndPlaySetup(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) {
      final settings = SettingsScope.of(sheetContext);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pass & Play', style: AppText.display(26)),
                          const SizedBox(height: 4),
                          Text('Two players share this phone.', style: AppText.body),
                        ],
                      ),
                    ),
                    const SidePortrait(side: Side.white, size: 40),
                    const SizedBox(width: 6),
                    const SidePortrait(side: Side.black, size: 40),
                  ],
                ),
                const SizedBox(height: 22),
                const Eyebrow('Clock'),
                TimeControlPicker(
                  value: settings.passPlayClock,
                  onChanged: (t) => settings.passPlayClock = t,
                ),
                const SizedBox(height: 22),
                GameButton(
                  label: 'Start game',
                  icon: Icons.play_arrow_rounded,
                  onPressed: () {
                    final clock = settings.passPlayClock;
                    final navigator = Navigator.of(context);
                    navigator.pop();
                    navigator.push(
                      MaterialPageRoute<void>(builder: (_) => GameScreen(timeControl: clock)),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
