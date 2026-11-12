import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../data/task_models.dart';
import '../data/task_repository.dart';

Future<void> toggleTaskDone(
  BuildContext context,
  WidgetRef ref,
  Task task,
) async {
  try {
    await ref
        .read(taskRepositoryProvider)
        .setDone(task.id, done: task.myCompletedAt == null);
    refreshTasks(ref);
  } catch (error) {
    if (context.mounted) showMessage(context, friendlyError(error));
  }
}

/// Lets the user pick how long to snooze, then saves it.
Future<void> snoozeTask(BuildContext context, WidgetRef ref, Task task) async {
  final now = DateTime.now();
  final tomorrowMorning = DateTime(now.year, now.month, now.day + 1, 9);
  final options = <(String, DateTime)>[
    ('10 minutes', now.add(const Duration(minutes: 10))),
    ('1 hour', now.add(const Duration(hours: 1))),
    ('3 hours', now.add(const Duration(hours: 3))),
    ('Tomorrow morning', tomorrowMorning),
  ];

  final until = await showModalBottomSheet<DateTime>(
    context: context,
    showDragHandle: true,
    // Sized to its content and scrollable, so it fits short screens.
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                'Remind me again in',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final (label, time) in options)
              ListTile(
                leading: const Icon(Icons.snooze_rounded),
                title: Text(label),
                subtitle: Text(formatWhen(time, now: now)),
                onTap: () => Navigator.pop(sheetContext, time),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
  if (until == null || !context.mounted) return;

  try {
    await ref.read(taskRepositoryProvider).snooze(task.id, until);
    refreshTasks(ref);
    if (context.mounted) {
      showMessage(context, 'Snoozed until ${formatWhen(until)}');
    }
  } catch (error) {
    if (context.mounted) showMessage(context, friendlyError(error));
  }
}
