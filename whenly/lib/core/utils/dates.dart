import 'package:intl/intl.dart';

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// "Today, 6:00 PM", "Tomorrow, 9:00 AM", "Thu 12 Nov, 11:59 PM".
String formatWhen(DateTime when, {DateTime? now}) {
  final today = _dateOnly(now ?? DateTime.now());
  final days = _dateOnly(when).difference(today).inDays;
  final time = DateFormat.jm().format(when);
  final day = switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    _ => DateFormat(
      when.year == today.year ? 'EEE d MMM' : 'd MMM y',
    ).format(when),
  };
  return '$day, $time';
}
