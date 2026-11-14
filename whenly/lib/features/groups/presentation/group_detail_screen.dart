import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'activity_tab.dart';
import 'invite_sheet.dart';
import 'members_tab.dart';
import 'report_dialog.dart';
import '../../tasks/presentation/group_tasks_tab.dart';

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
      if (context.mounted) context.go('/groups');
    } catch (error) {
      if (context.mounted) showMessage(context, friendlyError(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(groupProvider(groupId));

    return group.when(
      loading: () => AppScaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => AppScaffold(
        appBar: AppBar(),
        body: EmptyState(
          art: Art.cloud,
          title: 'Could not load this group',
          message: friendlyError(error),
        ),
      ),
      data: (group) {
        if (group == null) {
          return AppScaffold(
            appBar: AppBar(),
            body: const EmptyState(
              art: Art.ghost,
              title: 'Group not available',
              message: 'It was deleted, or you are no longer a member.',
            ),
          );
        }
        // The activity log is for the people who run the group.
        final showActivity = group.myRole.isManager;
        return DefaultTabController(
          length: showActivity ? 3 : 2,
          child: AppScaffold(
            floatingActionButton: group.canCreateTasks
                ? FloatingActionButton.extended(
                    onPressed: () =>
                        context.push('/groups/${group.id}/tasks/new'),
                    icon: const Icon(Icons.add_task_rounded),
                    label: const Text('Add task'),
                  )
                : null,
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
                    } else if (value == 'report') {
                      showReportDialog(
                        context,
                        ref,
                        groupId: group.id,
                        subject: 'this group',
                      );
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
                    if (group.myRole != GroupRole.owner)
                      const PopupMenuItem(
                        value: 'report',
                        child: Text('Report group'),
                      ),
                  ],
                ),
              ],
              bottom: TabBar(
                tabs: [
                  const Tab(text: 'Tasks'),
                  const Tab(text: 'Members'),
                  if (showActivity) const Tab(text: 'Activity'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                GroupTasksTab(group: group),
                MembersTab(group: group),
                if (showActivity) ActivityTab(groupId: group.id),
              ],
            ),
          ),
        );
      },
    );
  }
}
