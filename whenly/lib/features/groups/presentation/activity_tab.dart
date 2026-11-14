import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/art3d.dart';
import '../data/group_repository.dart';

IconData _iconFor(String kind) => switch (kind) {
  'member_joined' => Icons.person_add_alt_1_rounded,
  'member_left' => Icons.person_remove_rounded,
  'role_changed' => Icons.badge_rounded,
  'task_created' => Icons.add_task_rounded,
  'task_deleted' => Icons.delete_outline_rounded,
  'access_changed' => Icons.lock_rounded,
  'renamed' => Icons.edit_rounded,
  _ => Icons.history_rounded,
};

/// Who joined, left, changed roles or changed tasks. Owner and admins only.
class ActivityTab extends ConsumerWidget {
  const ActivityTab({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activity = ref.watch(groupActivityProvider(groupId));

    return RefreshIndicator(
      onRefresh: () => ref.refresh(groupActivityProvider(groupId).future),
      child: activity.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          art: Art.cloud,
          title: 'Could not load the activity',
          message: friendlyError(error),
        ),
        data: (entries) {
          if (entries.isEmpty) {
            return const EmptyState(
              art: Art.hourglass,
              title: 'No activity yet',
              message: 'Joins, role changes and task changes will show here.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.only(top: 4, bottom: 96),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return ListTile(
                leading: Icon(
                  _iconFor(entry.kind),
                  color: theme.colorScheme.primary,
                ),
                title: Text(entry.summary),
                subtitle: Text(formatWhen(entry.createdAt)),
              );
            },
          );
        },
      ),
    );
  }
}
