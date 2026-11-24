import 'package:flutter/material.dart';

import '../../game/chess_clock.dart';
import '../../ui/kit.dart';

/// "No clock" and each preset time control, as one selector.
class TimeControlPicker extends StatelessWidget {
  const TimeControlPicker({super.key, required this.value, required this.onChanged});

  /// The chosen clock, or null for no clock.
  final TimeControl? value;
  final ValueChanged<TimeControl?> onChanged;

  @override
  Widget build(BuildContext context) {
    return PillSelector<TimeControl?>(
      options: [null, ...TimeControl.presets],
      value: value,
      onChanged: onChanged,
      label: (t) => t?.label ?? 'No clock',
    );
  }
}
