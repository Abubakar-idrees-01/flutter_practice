import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/feedback.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_widgets.dart';
import 'invite_sheet.dart';
import 'members_tab.dart';

class GroupDetailScreen extends ConsumerWidget {
  const GroupDetailScreen({super.key, required this.groupId});

  final String groupId;

  Future<void> _leave(
    BuildContext context,
    WidgetRef ref,
    GroupSummary group,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Leave "${group.name}"?',
      message: 'You will stop getting its tasks and reminders.',
      confirmLabel: 'Leave',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(groupRepositoryProvider).leave(group.id);
      ref.invalidate(myGroupsProvider);
      if (context.mounted) context.go('/');
    } catch (error) {
      if (context.mounted) showMessage(context, friendlyError(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(groupProvider(groupId));

    return group.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load this group',
          message: friendlyError(error),
        ),
      ),
      data: (group) {
        if (group == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.lock_outline,
              title: 'Group not available',
              message: 'It was deleted, or you are no longer a member.',
            ),
          );
        }
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(group.name),
              actions: [
                if (group.myRole.isManager)
                  IconButton(
                    tooltip: 'Invite people',
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    onPressed: () => showInviteSheet(context, group.id),
                  ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'settings') {
                      context.push('/groups/${group.id}/settings');
                    } else if (value == 'leave') {
                      _leave(context, ref, group);
                    }
                  },
                  itemBuilder: (context) => [
                    if (group.myRole == GroupRole.owner)
                      const PopupMenuItem(
                        value: 'settings',
                        child: Text('Group settings'),
                      )
                    else
                      const PopupMenuItem(
                        value: 'leave',
                        child: Text('Leave group'),
                      ),
                  ],
                ),
              ],
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Tasks'),
                  Tab(text: 'Members'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                const EmptyState(
                  icon: Icons.task_alt,
                  title: 'Tasks are coming next',
                  message: 'This tab will show the group\'s tasks.',
                ),
                MembersTab(group: group),
              ],
            ),
          ),
        );
      },
    );
  }
}
