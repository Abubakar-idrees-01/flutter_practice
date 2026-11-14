import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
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
      // Sized to its content and scrollable, so it fits short screens.
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Art3D(Art.rocket, size: 36),
                title: const Text('Create a group'),
                subtitle: const Text('Start a new group and invite people'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.push('/groups/new');
                },
              ),
              ListTile(
                leading: const Art3D(Art.search, size: 36),
                title: const Text('Find a group'),
                subtitle: const Text('Search public and private groups'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.push('/groups/find');
                },
              ),
              if (!kIsWeb)
                ListTile(
                  leading: const Art3D(Art.sparkles, size: 36),
                  title: const Text('Scan a QR code'),
                  subtitle: const Text('From someone\'s invite screen'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    context.push('/groups/scan');
                  },
                ),
              ListTile(
                leading: const Art3D(Art.key, size: 36),
                title: const Text('Join with invite code'),
                subtitle: const Text('For hidden groups'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  joinWithInviteCode(context, ref);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(myGroupsProvider);

    return AppScaffold(
      background: false,
      appBar: AppBar(title: const Text('Groups')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOptions(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add group'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myGroupsProvider.future),
        child: groups.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => EmptyState(
            art: Art.cloud,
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
                art: Art.people,
                title: 'No groups yet',
                message:
                    'Create a group or join one to start sharing reminders.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: groups.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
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
    return SoftCard(
      onTap: () => context.push('/groups/${group.id}'),
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      child: Row(
        children: [
          Art3D(visibilityArt(group.visibility), size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  '$members ${members == 1 ? 'member' : 'members'} · '
                  '${tasks == 0 ? 'nothing to do' : '$tasks to do'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          RoleChip(group.myRole),
        ],
      ),
    );
  }
}
