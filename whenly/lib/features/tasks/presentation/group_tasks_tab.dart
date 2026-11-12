import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/feedback.dart';
import '../../../core/widgets/art3d.dart';
import '../../groups/data/group_models.dart';
import '../data/task_repository.dart';
import 'task_card.dart';

class GroupTasksTab extends ConsumerWidget {
  const GroupTasksTab({super.key, required this.group});

  final GroupSummary group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(groupTasksProvider(group.id));
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(groupTasksProvider(group.id).future),
      child: tasks.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          art: Art.cloud,
          title: 'Could not load tasks',
          message: friendlyError(error),
        ),
        data: (tasks) {
          if (tasks.isEmpty) {
            return EmptyState(
              art: Art.clipboard,
              title: 'No tasks yet',
              message: group.canCreateTasks
                  ? 'Tap "Add task" to create the first one.'
                  : 'Tasks added by the group admins will show here.',
            );
          }
          final now = DateTime.now();
          final open = sortOpenTasks(tasks.where((t) => !t.isDone), now);
          final done = tasks.where((t) => t.isDone).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              for (final task in open) ...[
                TaskCard(task),
                const SizedBox(height: 12),
              ],
              if (done.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
                  child: Text(
                    'Done (${done.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                for (final task in done) ...[
                  TaskCard(task),
                  const SizedBox(height: 12),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}
