import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/task_models.dart';
import 'task_actions.dart';

Color priorityColor(TaskPriority priority) => switch (priority) {
  TaskPriority.high => AppColors.danger,
  TaskPriority.medium => AppColors.warning,
  TaskPriority.low => AppColors.success,
};

/// Open tasks in the order people should deal with them: overdue first, then
/// by deadline, with snoozed ones last.
List<Task> sortOpenTasks(Iterable<Task> tasks, DateTime now) {
  int rank(Task task) => switch (task.status(now)) {
    TaskStatus.overdue => 0,
    TaskStatus.todo => 1,
    TaskStatus.snoozed => 2,
    TaskStatus.done => 3,
  };
  final far = DateTime(9999);
  return tasks.toList()..sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    return (a.dueAt ?? far).compareTo(b.dueAt ?? far);
  });
}

class TaskCard extends ConsumerWidget {
  const TaskCard(this.task, {super.key, this.showGroup = false});

  final Task task;

  /// Show which group the task belongs to (used on the Today screen).
  final bool showGroup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final status = task.status(now);
    final done = status == TaskStatus.done;
    final muted = scheme.onSurfaceVariant;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(4, 10, 14, 10),
      onTap: () => context.push('/tasks/${task.id}'),
      child: Row(
        children: [
          _DoneButton(
            done: done,
            onTap: task.canAct
                ? () => toggleTaskDone(context, ref, task)
                : null,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: done ? muted : scheme.onSurface,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (task.dueAt != null)
                      _Pill(
                        icon: Icons.schedule_rounded,
                        label: formatWhen(task.dueAt!, now: now),
                        color: status == TaskStatus.overdue
                            ? AppColors.danger
                            : muted,
                      ),
                    if (status == TaskStatus.snoozed)
                      _Pill(
                        icon: Icons.snooze_rounded,
                        label: 'Snoozed',
                        color: scheme.primary,
                      ),
                    if (showGroup)
                      _Pill(
                        icon: Icons.groups_rounded,
                        label: task.groupName,
                        color: muted,
                      )
                    else
                      _Pill(
                        icon: task.isForEveryone
                            ? Icons.groups_rounded
                            : Icons.person_rounded,
                        label: task.assigneeLabel,
                        color: muted,
                      ),
                    if (task.canSeeProgress &&
                        task.isForEveryone &&
                        (task.targetCount ?? 0) > 1)
                      _Pill(
                        icon: Icons.done_all_rounded,
                        label: '${task.doneCount}/${task.targetCount}',
                        color: muted,
                      ),
                    if (task.ringAlarm && task.remindAt != null && !done)
                      _Pill(
                        icon: Icons.alarm_rounded,
                        label: 'Alarm',
                        color: scheme.primary,
                      ),
                    if (task.recurrence != TaskRecurrence.none)
                      _Pill(
                        icon: Icons.repeat_rounded,
                        label: task.recurrence.label,
                        color: muted,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Tooltip(
            message: '${task.priority.label} priority',
            child: Container(
              width: 6,
              height: 36,
              decoration: BoxDecoration(
                color: priorityColor(task.priority)
                    .withValues(alpha: done ? 0.35 : 1),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DoneButton extends StatelessWidget {
  const _DoneButton({required this.done, required this.onTap});

  final bool done;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: onTap == null
          ? null
          : done
          ? 'Mark as not done'
          : 'Mark as done',
      onPressed: onTap,
      icon: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? AppColors.success : Colors.transparent,
          border: Border.all(
            width: 2,
            color: done
                ? AppColors.success
                : scheme.outline.withValues(alpha: onTap == null ? 0.35 : 0.9),
          ),
        ),
        child: done
            ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
            : null,
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
