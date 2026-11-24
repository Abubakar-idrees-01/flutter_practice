import 'package:flutter/material.dart';

import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';
import 'widgets/time_control_picker.dart';

/// A bottom sheet to choose a clock, then start a Pass & Play game.
Future<void> showPassAndPlaySetup(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceHigh,
    showDragHandle: true,
    builder: (sheetContext) {
      final settings = SettingsScope.of(sheetContext);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pass & Play',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Two players share this phone. Choose a clock:',
                  style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                ),
                const SizedBox(height: 16),
                TimeControlPicker(
                  value: settings.passPlayClock,
                  onChanged: (t) => settings.passPlayClock = t,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    final clock = settings.passPlayClock;
                    final navigator = Navigator.of(context);
                    navigator.pop();
                    navigator.push(
                      MaterialPageRoute<void>(builder: (_) => GameScreen(timeControl: clock)),
                    );
                  },
                  child: const Text('Start game'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
