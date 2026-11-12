import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/feedback.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_widgets.dart';
import 'join_dialogs.dart';

class MyGroupsScreen extends ConsumerWidget {
  const MyGroupsScreen({super.key});

  void _showAddOptions(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.group_add_outlined),
              title: const Text('Create a group'),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push('/groups/new');
              },
            ),
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('Find a group'),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push('/groups/find');
              },
            ),
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: const Text('Join with invite code'),
              onTap: () {
                Navigator.pop(sheetContext);
                joinWithInviteCode(context, ref);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(myGroupsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My groups'),
        actions: [
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOptions(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add group'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myGroupsProvider.future),
        child: groups.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load your groups',
            message: friendlyError(error),
            action: OutlinedButton(
              onPressed: () => ref.invalidate(myGroupsProvider),
              child: const Text('Try again'),
            ),
          ),
          data: (groups) {
            if (groups.isEmpty) {
              return const EmptyState(
                icon: Icons.groups_outlined,
                title: 'No groups yet',
                message:
                    'Create a group or join one to start sharing reminders.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: groups.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _GroupCard(groups[index]),
            );
          },
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard(this.group);

  final GroupSummary group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tasks = group.openTaskCount;
    final members = group.memberCount;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(child: Icon(visibilityIcon(group.visibility))),
        title: Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '$members ${members == 1 ? 'member' : 'members'} · '
          '${tasks == 0 ? 'nothing to do' : '$tasks to do'}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: RoleChip(group.myRole),
        onTap: () => context.push('/groups/${group.id}'),
      ),
    );
  }
}
