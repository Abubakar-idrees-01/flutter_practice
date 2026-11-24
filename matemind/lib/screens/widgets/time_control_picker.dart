import 'package:flutter/material.dart';

import '../../game/chess_clock.dart';
import '../../theme/app_theme.dart';

/// Chips for "No clock" and each preset time control.
class TimeControlPicker extends StatelessWidget {
  const TimeControlPicker({super.key, required this.value, required this.onChanged});

  /// The chosen clock, or null for no clock.
  final TimeControl? value;
  final ValueChanged<TimeControl?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(TimeControl? control) {
      final selected = control == value;
      return ChoiceChip(
        label: Text(control?.label ?? 'No clock'),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onChanged(control),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: selected ? AppColors.ink : AppColors.text,
        ),
        selectedColor: AppColors.gold,
        backgroundColor: AppColors.surface,
        side: BorderSide(color: selected ? AppColors.gold : AppColors.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [chip(null), for (final t in TimeControl.presets) chip(t)],
    );
  }
}
