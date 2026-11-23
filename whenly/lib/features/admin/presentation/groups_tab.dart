import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/admin_repository.dart';
import 'admin_widgets.dart';

/// Every group, hidden and private ones too, newest first.
class GroupsTab extends ConsumerStatefulWidget {
  const GroupsTab({super.key});

  @override
  ConsumerState<GroupsTab> createState() => _GroupsTabState();
}

class _GroupsTabState extends ConsumerState<GroupsTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return AdminAsyncList<AdminGroup>(
      value: ref.watch(adminGroupsProvider(_query)),
      onRefresh: () => ref.refresh(adminGroupsProvider(_query).future),
      emptyArt: Art.search,
      emptyTitle: 'No groups found',
      header: [
        AdminSearchField(
          hint: 'Search groups by name',
          onChanged: (query) => setState(() => _query = query),
        ),
        const SizedBox(height: 16),
      ],
      itemBuilder: (group) => _GroupCard(group),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard(this.group);

  final AdminGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SoftCard(
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          builder: (_, controller) =>
              _GroupSheet(group: group, controller: controller),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'Owner ${group.ownerName ?? 'unknown'} · '
                  'created ${formatWhen(group.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Pill(group.visibility.label),
                    Pill('${group.memberCount} members'),
                    Pill('${group.taskCount} tasks'),
                    if (group.openReportCount > 0)
                      Pill(
                        '${group.openReportCount} open '
                        '${group.openReportCount == 1 ? 'report' : 'reports'}',
                        color: scheme.error,
                        icon: Icons.report_rounded,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

class _GroupSheet extends ConsumerWidget {
  const _GroupSheet({required this.group, required this.controller});

  final AdminGroup group;
  final ScrollController controller;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final result = await showStaffDialog(
      context,
      title: 'Delete "${group.name}"?',
      intro:
          'The group, its ${group.taskCount} tasks and comments are removed '
          'for all ${group.memberCount} members. The owner is told the '
          'reason. This cannot be undone.',
      textLabel: 'Reason (the owner sees this)',
      textRequired: true,
      confirmLabel: 'Delete group',
    );
    if (result == null || !context.mounted) return;
    await runStaffAction(
      context,
      () =>
          ref.read(adminRepositoryProvider).deleteGroup(group.id, result.text),
      done: 'Group deleted',
      refresh: () {
        refreshAdmin(ref);
        if (context.mounted) Navigator.pop(context);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final members = ref.watch(adminGroupMembersProvider(group.id));

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Text(group.name, style: theme.textTheme.titleLarge),
        if (group.description.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(group.description),
        ],
        const SizedBox(height: 8),
        Text(
          '${group.visibility.label} · ${group.memberCount} members · '
          '${group.taskCount} tasks · created ${formatWhen(group.createdAt)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
            onPressed: () => _delete(context, ref),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete group'),
          ),
        ),
        const SizedBox(height: 24),
        Text('Members', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ...members.when(
          loading: () => const [
            Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (error, _) => [const Text('Could not load the members.')],
          data: (members) => [
            for (final member in members)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  member.fullName.isEmpty ? 'No name' : member.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  member.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(member.role.label),
              ),
          ],
        ),
      ],
    );
  }
}
