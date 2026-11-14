import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/art3d.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_widgets.dart';
import 'report_dialog.dart';

class MembersTab extends ConsumerWidget {
  const MembersTab({super.key, required this.group});

  final GroupSummary group;

  /// Mirrors the server rules: the owner manages everyone else, an admin can
  /// only remove members and viewers.
  bool _canManage(GroupMember member, String? myId) {
    if (member.userId == myId || member.role == GroupRole.owner) return false;
    if (group.myRole == GroupRole.owner) return true;
    return group.myRole == GroupRole.admin &&
        (member.role == GroupRole.member || member.role == GroupRole.viewer);
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      ref.invalidate(groupMembersProvider(group.id));
      ref.invalidate(blockedMembersProvider(group.id));
      ref.invalidate(groupActivityProvider(group.id));
      ref.invalidate(myGroupsProvider);
    } catch (error) {
      if (context.mounted) showMessage(context, friendlyError(error));
    }
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    GroupMember member, {
    required bool block,
  }) async {
    final confirmed = await confirmAction(
      context,
      title: block
          ? 'Remove and block ${member.fullName}?'
          : 'Remove ${member.fullName}?',
      message: block
          ? 'They lose access and cannot join this group again, '
                'even with the password or an invite code.'
          : 'They will lose access to this group and its tasks.',
      confirmLabel: block ? 'Remove and block' : 'Remove',
    );
    if (!confirmed || !context.mounted) return;
    await _run(
      context,
      ref,
      () => ref
          .read(groupRepositoryProvider)
          .removeMember(group.id, member.userId, block: block),
    );
  }

  void _showActions(
    BuildContext context,
    WidgetRef ref,
    GroupMember member, {
    required bool manageable,
  }) {
    final danger = Theme.of(context).colorScheme.error;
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
                title: Text(
                  member.fullName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text('Role: ${member.role.label}'),
              ),
              if (manageable && group.myRole == GroupRole.owner)
                for (final role in const [
                  GroupRole.admin,
                  GroupRole.member,
                  GroupRole.viewer,
                ])
                  if (role != member.role)
                    ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: Text('Make ${role.label.toLowerCase()}'),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _run(
                          context,
                          ref,
                          () => ref
                              .read(groupRepositoryProvider)
                              .setMemberRole(group.id, member.userId, role),
                        );
                      },
                    ),
              if (manageable) ...[
                ListTile(
                  leading: Icon(Icons.person_remove_outlined, color: danger),
                  title: const Text('Remove from group'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _remove(context, ref, member, block: false);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.block_rounded, color: danger),
                  title: const Text('Remove and block'),
                  subtitle: const Text('They cannot join again'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _remove(context, ref, member, block: true);
                  },
                ),
              ],
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report to Whenly'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  showReportDialog(
                    context,
                    ref,
                    groupId: group.id,
                    subject: member.fullName,
                    userId: member.userId,
                  );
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
    final theme = Theme.of(context);
    final members = ref.watch(groupMembersProvider(group.id));
    final myId = ref.watch(currentUserProvider)?.id;
    // Only managers may ask the server for the blocked list.
    final blocked = group.myRole.isManager
        ? ref.watch(blockedMembersProvider(group.id)).value ?? const []
        : const <BlockedMember>[];

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(blockedMembersProvider(group.id));
        ref.invalidate(groupMembersProvider(group.id));
        await ref.read(groupMembersProvider(group.id).future);
      },
      child: members.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          art: Art.cloud,
          title: 'Could not load members',
          message: friendlyError(error),
        ),
        data: (members) => ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            for (final member in members)
              ListTile(
                leading: CircleAvatar(
                  child: Text(member.fullName.characters.first.toUpperCase()),
                ),
                title: Text(
                  member.userId == myId
                      ? '${member.fullName} (you)'
                      : member.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: RoleChip(member.role),
                onTap: member.userId == myId
                    ? null
                    : () => _showActions(
                        context,
                        ref,
                        member,
                        manageable: _canManage(member, myId),
                      ),
              ),
            if (blocked.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                child: Text(
                  'Blocked (${blocked.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final person in blocked)
                ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.block_rounded)),
                  title: Text(
                    person.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: TextButton(
                    onPressed: () => _run(
                      context,
                      ref,
                      () => ref
                          .read(groupRepositoryProvider)
                          .unblock(group.id, person.userId),
                    ),
                    child: const Text('Unblock'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
