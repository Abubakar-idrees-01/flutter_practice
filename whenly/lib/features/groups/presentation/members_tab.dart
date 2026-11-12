import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/art3d.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_widgets.dart';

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
      ref.invalidate(myGroupsProvider);
    } catch (error) {
      if (context.mounted) showMessage(context, friendlyError(error));
    }
  }

  void _showActions(BuildContext context, WidgetRef ref, GroupMember member) {
    final repository = ref.read(groupRepositoryProvider);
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
                subtitle: Text('Current role: ${member.role.label}'),
              ),
              if (group.myRole == GroupRole.owner)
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
                          () => repository.setMemberRole(
                            group.id,
                            member.userId,
                            role,
                          ),
                        );
                      },
                    ),
              ListTile(
                leading: Icon(
                  Icons.person_remove_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('Remove from group'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final confirmed = await confirmAction(
                    context,
                    title: 'Remove ${member.fullName}?',
                    message:
                        'They will lose access to this group and its tasks.',
                    confirmLabel: 'Remove',
                  );
                  if (!confirmed || !context.mounted) return;
                  await _run(
                    context,
                    ref,
                    () => repository.removeMember(group.id, member.userId),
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
    final members = ref.watch(groupMembersProvider(group.id));
    final myId = ref.watch(currentUserProvider)?.id;

    return RefreshIndicator(
      onRefresh: () => ref.refresh(groupMembersProvider(group.id).future),
      child: members.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          art: Art.cloud,
          title: 'Could not load members',
          message: friendlyError(error),
        ),
        data: (members) => ListView.builder(
          padding: const EdgeInsets.only(bottom: 96),
          itemCount: members.length,
          itemBuilder: (context, index) {
            final member = members[index];
            final isMe = member.userId == myId;
            final manageable = _canManage(member, myId);
            return ListTile(
              leading: CircleAvatar(
                child: Text(member.fullName.characters.first.toUpperCase()),
              ),
              title: Text(isMe ? '${member.fullName} (you)' : member.fullName),
              trailing: RoleChip(member.role),
              onTap: manageable
                  ? () => _showActions(context, ref, member)
                  : null,
            );
          },
        ),
      ),
    );
  }
}
