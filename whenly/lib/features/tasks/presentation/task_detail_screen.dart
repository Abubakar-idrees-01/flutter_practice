import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/task_models.dart';
import '../data/task_repository.dart';
import 'comments_card.dart';
import 'task_actions.dart';
import 'task_card.dart';

class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  Future<void> _delete(BuildContext context, WidgetRef ref, Task task) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete this task?',
      message: 'It will be removed for everyone in ${task.groupName}.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(taskRepositoryProvider).delete(task.id);
      refreshTasks(ref);
      if (context.mounted) context.pop();
    } catch (error) {
      if (context.mounted) showMessage(context, friendlyError(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(taskProvider(taskId));

    return task.when(
      loading: () => AppScaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => AppScaffold(
        appBar: AppBar(),
        body: EmptyState(
          art: Art.cloud,
          title: 'Could not load this task',
          message: friendlyError(error),
        ),
      ),
      data: (task) {
        if (task == null) {
          return AppScaffold(
            appBar: AppBar(),
            body: const EmptyState(
              art: Art.ghost,
              title: 'Task not available',
              message: 'It was deleted, or you left the group.',
            ),
          );
        }
        return AppScaffold(
          appBar: AppBar(
            title: const Text('Task'),
            actions: [
              if (task.canEdit) ...[
                IconButton(
                  tooltip: 'Edit task',
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: () => context.push('/tasks/${task.id}/edit'),
                ),
                IconButton(
                  tooltip: 'Delete task',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => _delete(context, ref, task),
                ),
              ],
            ],
          ),
          bottomNavigationBar: task.canAct ? _ActionBar(task: task) : null,
          body: RefreshIndicator(
            onRefresh: () async {
              refreshTasks(ref);
              await ref.read(taskProvider(taskId).future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _Header(task: task),
                if (task.description.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SoftCard(child: Text(task.description)),
                ],
                const SizedBox(height: 16),
                _Details(task: task),
                if (task.canSeeProgress) ...[
                  const SizedBox(height: 16),
                  _Progress(task: task),
                ],
                const SizedBox(height: 16),
                CommentsCard(task: task),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = task.status(DateTime.now());
    final (art, label) = switch (status) {
      TaskStatus.done => (Art.check, 'Done'),
      TaskStatus.overdue => (Art.fire, 'Overdue'),
      TaskStatus.snoozed => (Art.zzz, 'Snoozed'),
      TaskStatus.todo => (Art.bell, 'To do'),
    };
    return SoftCard(
      gradient: AppColors.brandGradient,
      radius: 28,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${task.groupName} · $label',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  task.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Art3D(art, size: 76),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final overdue = task.status(DateTime.now()) == TaskStatus.overdue;
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          _InfoRow(
            icon: Icons.event_rounded,
            label: 'Deadline',
            value: task.dueAt == null ? 'No deadline' : formatWhen(task.dueAt!),
            valueColor: overdue ? AppColors.danger : null,
          ),
          _InfoRow(
            icon: Icons.notifications_active_rounded,
            label: 'Reminder',
            value: task.remindAt == null ? 'None' : formatWhen(task.remindAt!),
          ),
          if (task.mySnoozedUntil != null &&
              task.mySnoozedUntil!.isAfter(DateTime.now()))
            _InfoRow(
              icon: Icons.snooze_rounded,
              label: 'Snoozed until',
              value: formatWhen(task.mySnoozedUntil!),
            ),
          if (task.ringAlarm && task.remindAt != null)
            const _InfoRow(
              icon: Icons.alarm_rounded,
              label: 'Alarm',
              value: 'Rings until stopped',
            ),
          _InfoRow(
            icon: Icons.repeat_rounded,
            label: 'Repeats',
            value: task.recurrence.label,
          ),
          _InfoRow(
            icon: task.isForEveryone
                ? Icons.groups_rounded
                : Icons.person_rounded,
            label: 'Assigned to',
            value: task.assigneeLabel,
          ),
          _InfoRow(
            icon: Icons.flag_rounded,
            label: 'Priority',
            value: task.priority.label,
            valueColor: priorityColor(task.priority),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall?.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final progress = ref.watch(taskProgressProvider(task.id));
    final done = task.doneCount ?? 0;
    final target = task.targetCount ?? 0;

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Progress', style: theme.textTheme.titleMedium),
              ),
              Text(
                '$done of $target done',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: target == 0 ? 0 : (done / target).clamp(0, 1).toDouble(),
              minHeight: 10,
              color: AppColors.success,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                task.showProgress
                    ? Icons.visibility_rounded
                    : Icons.lock_rounded,
                size: 14,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  task.showProgress
                      ? 'All members can see this'
                      : 'Only the owner and admins can see this',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          progress.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(friendlyError(error)),
            ),
            data: (people) => Column(
              children: [
                for (final person in people)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          person.isDone
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: person.isDone
                              ? AppColors.success
                              : theme.colorScheme.outline,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            person.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (person.isDone)
                          Text(
                            formatWhen(person.completedAt!),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBar extends ConsumerWidget {
  const _ActionBar({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = task.myCompletedAt != null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            if (!done) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 54),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                onPressed: () => snoozeTask(context, ref, task),
                icon: const Icon(Icons.snooze_rounded),
                label: const Text('Snooze', softWrap: false),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: done
                  ? OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      onPressed: () => toggleTaskDone(context, ref, task),
                      icon: const Icon(Icons.undo_rounded),
                      label: const Text('Mark as not done'),
                    )
                  : FilledButton.icon(
                      onPressed: () => toggleTaskDone(context, ref, task),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Mark as done'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
