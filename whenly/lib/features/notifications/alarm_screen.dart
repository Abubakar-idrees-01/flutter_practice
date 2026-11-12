import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/dates.dart';
import '../../core/utils/feedback.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/art3d.dart';
import '../../core/widgets/soft_card.dart';
import '../tasks/data/task_models.dart';
import '../tasks/data/task_repository.dart';
import 'alarm_service.dart';

/// The page behind a ringing alarm: one task, with big Done and Snooze buttons.
class AlarmScreen extends ConsumerStatefulWidget {
  const AlarmScreen({super.key, required this.taskId});

  final String taskId;

  @override
  ConsumerState<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends ConsumerState<AlarmScreen> {
  bool _busy = false;

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  /// Silences the alarm, runs [action], then leaves the page.
  Future<void> _finish(String message, Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    await AlarmService.stop(widget.taskId);
    try {
      await action();
      refreshTasks(ref);
      if (mounted) {
        showMessage(context, message);
        _close();
      }
    } catch (error) {
      if (mounted) {
        showMessage(context, friendlyError(error));
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _done() => _finish(
    'Marked as done',
    () => ref.read(taskRepositoryProvider).setDone(widget.taskId, done: true),
  );

  Future<void> _snooze(Duration duration, String label) => _finish(
    'Snoozed for $label',
    () => ref
        .read(taskRepositoryProvider)
        .snooze(widget.taskId, DateTime.now().add(duration)),
  );

  Future<void> _stopOnly() async {
    await AlarmService.stop(widget.taskId);
    if (mounted) _close();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final task = ref.watch(taskProvider(widget.taskId));

    return AppScaffold(
      body: SafeArea(
        child: task.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => EmptyState(
            art: Art.cloud,
            title: 'Could not load this task',
            message: friendlyError(error),
            action: OutlinedButton(
              onPressed: _stopOnly,
              child: const Text('Stop ringing'),
            ),
          ),
          data: (task) {
            if (task == null) {
              return EmptyState(
                art: Art.ghost,
                title: 'Task not available',
                message: 'It was deleted, or you left the group.',
                action: OutlinedButton(
                  onPressed: _stopOnly,
                  child: const Text('Close'),
                ),
              );
            }
            return _AlarmBody(
              task: task,
              theme: theme,
              busy: _busy,
              onDone: _done,
              onSnooze: _snooze,
              onStop: _stopOnly,
            );
          },
        ),
      ),
    );
  }
}

class _AlarmBody extends StatelessWidget {
  const _AlarmBody({
    required this.task,
    required this.theme,
    required this.busy,
    required this.onDone,
    required this.onSnooze,
    required this.onStop,
  });

  final Task task;
  final ThemeData theme;
  final bool busy;
  final VoidCallback onDone;
  final void Function(Duration duration, String label) onSnooze;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final muted = theme.colorScheme.onSurfaceVariant;
    final alreadyDone = task.myCompletedAt != null;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  const SizedBox(height: 16),
                  const Art3D(Art.alarm, size: 136),
                  const SizedBox(height: 20),
                  Text(
                    task.groupName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(color: muted),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    task.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                  if (task.dueAt != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Deadline: ${formatWhen(task.dueAt!)}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(color: muted),
                    ),
                  ],
                  if (task.description.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    SoftCard(
                      child: Text(
                        task.description,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
                  if (task.canAct && !alreadyDone) ...[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(64),
                      ),
                      onPressed: busy ? null : onDone,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Done'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(54),
                            ),
                            onPressed: busy
                                ? null
                                : () => onSnooze(
                                    const Duration(minutes: 10),
                                    '10 minutes',
                                  ),
                            child: const Text('Snooze 10 min'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(54),
                            ),
                            onPressed: busy
                                ? null
                                : () => onSnooze(
                                    const Duration(hours: 1),
                                    '1 hour',
                                  ),
                            child: const Text('Snooze 1 hour'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  TextButton(
                    onPressed: busy ? null : onStop,
                    child: Text(alreadyDone ? 'Close' : 'Just stop ringing'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
