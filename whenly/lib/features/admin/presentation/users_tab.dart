import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../../profile/data/profile_repository.dart';
import '../data/admin_repository.dart';
import 'admin_widgets.dart';

/// Find any account by name or email, newest first.
class UsersTab extends ConsumerStatefulWidget {
  const UsersTab({super.key});

  @override
  ConsumerState<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends ConsumerState<UsersTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return AdminAsyncList<AdminUser>(
      value: ref.watch(adminUsersProvider(_query)),
      onRefresh: () => ref.refresh(adminUsersProvider(_query).future),
      emptyArt: Art.search,
      emptyTitle: 'Nobody found',
      header: [
        AdminSearchField(
          hint: 'Search by name or email',
          onChanged: (query) => setState(() => _query = query),
        ),
        const SizedBox(height: 16),
      ],
      itemBuilder: (user) => _UserCard(user),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard(this.user);

  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SoftCard(
      onTap: () => showUserSheet(context, user),
      child: Row(
        children: [
          CircleAvatar(
            child: Text(user.displayName.characters.first.toUpperCase()),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  user.email,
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
                    if (user.isStaff)
                      Pill(user.roleLabel, color: scheme.primary),
                    if (user.isBanned)
                      Pill(
                        'Banned ${banEndLabel(user.bannedUntil)}',
                        color: scheme.error,
                        icon: Icons.block_rounded,
                      ),
                    if (user.reportCount > 0)
                      Pill(
                        '${user.reportCount} '
                        '${user.reportCount == 1 ? 'report' : 'reports'}',
                        icon: Icons.report_rounded,
                      ),
                    Pill(
                      '${user.groupCount} '
                      '${user.groupCount == 1 ? 'group' : 'groups'}',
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

Future<void> showUserSheet(BuildContext context, AdminUser user) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (_, controller) =>
          _UserSheet(user: user, controller: controller),
    ),
  );
}

class _UserSheet extends ConsumerWidget {
  const _UserSheet({required this.user, required this.controller});

  final AdminUser user;
  final ScrollController controller;

  void _done(BuildContext context, WidgetRef ref) {
    refreshAdmin(ref);
    // The list behind refreshes; close so the next look uses fresh data.
    if (context.mounted) Navigator.pop(context);
  }

  Future<void> _warn(BuildContext context, WidgetRef ref) async {
    final result = await showStaffDialog(
      context,
      title: 'Warn ${user.displayName}',
      intro:
          'They get your message in the app and as a notification, with '
          'the ban that follows if it continues.',
      banQuestion: 'If it continues, ban them for',
      textLabel: 'What is the warning about?',
      textRequired: true,
      confirmLabel: 'Send warning',
      destructive: false,
    );
    if (result == null || !context.mounted) return;
    await runStaffAction(
      context,
      () => ref
          .read(adminRepositoryProvider)
          .warnUser(user.id, result.text, result.banDays),
      done: 'Warning sent',
      refresh: () => _done(context, ref),
    );
  }

  Future<void> _ban(BuildContext context, WidgetRef ref) async {
    final result = await showStaffDialog(
      context,
      title: 'Ban ${user.displayName}?',
      intro:
          'Their account cannot sign in until the ban ends. They see the '
          'reason when they can use the app again.',
      banQuestion: 'Ban for',
      textLabel: 'Reason',
      textRequired: true,
      confirmLabel: 'Ban account',
    );
    if (result == null || !context.mounted) return;
    await runStaffAction(
      context,
      () => ref
          .read(adminRepositoryProvider)
          .banUser(user.id, result.banDays, result.text),
      done: 'Account banned',
      refresh: () => _done(context, ref),
    );
  }

  Future<void> _unban(BuildContext context, WidgetRef ref) async {
    await runStaffAction(
      context,
      () => ref.read(adminRepositoryProvider).unbanUser(user.id),
      done: '${user.displayName} can sign in again',
      refresh: () => _done(context, ref),
    );
  }

  Future<void> _setRole(
    BuildContext context,
    WidgetRef ref,
    String role,
  ) async {
    final makeMod = role == 'moderator';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          makeMod
              ? 'Make ${user.displayName} a moderator?'
              : 'Remove ${user.displayName} as moderator?',
        ),
        content: Text(
          makeMod
              ? 'They can review reports, warn, ban and unban people, and '
                    'delete groups. They cannot change staff, send '
                    'announcements or read the history.'
              : 'They become a normal user and lose the Admin screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(makeMod ? 'Make moderator' : 'Remove moderator'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await runStaffAction(
      context,
      () => ref.read(adminRepositoryProvider).setRole(user.id, role),
      done: makeMod ? 'Moderator added' : 'Moderator removed',
      refresh: () => _done(context, ref),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final me = ref.watch(myProfileProvider).value;
    final isMe = me?.id == user.id;
    final canManageRoles =
        (me?.isSuperAdmin ?? false) && !isMe && user.appRole != 'super_admin';
    final groups = ref.watch(adminUserGroupsProvider(user.id));

    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Text(user.displayName, style: theme.textTheme.titleLarge),
        Text(
          user.email,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (user.isBanned) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'Banned ${banEndLabel(user.bannedUntil)}'
              '${user.banReason == null ? '' : '\nReason: ${user.banReason}'}',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (!isMe && !user.isStaff)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _warn(context, ref),
                icon: const Icon(Icons.warning_amber_rounded),
                label: const Text('Warn'),
              ),
              if (user.isBanned)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(88, 44),
                  ),
                  onPressed: () => _unban(context, ref),
                  icon: const Icon(Icons.lock_open_rounded),
                  label: const Text('Unban'),
                )
              else
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                  ),
                  onPressed: () => _ban(context, ref),
                  icon: const Icon(Icons.block_rounded),
                  label: const Text('Ban'),
                ),
            ],
          ),
        if (canManageRoles && !user.isBanned) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _setRole(
              context,
              ref,
              user.appRole == 'moderator' ? 'user' : 'moderator',
            ),
            icon: const Icon(Icons.shield_outlined),
            label: Text(
              user.appRole == 'moderator'
                  ? 'Remove moderator'
                  : 'Make moderator',
            ),
          ),
        ],
        if (user.isStaff && !canManageRoles && !isMe)
          Text(
            'Staff accounts cannot be warned or banned.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 24),
        Text('Details', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        fact('Role', user.roleLabel),
        fact('Plan', user.plan == 'pro' ? 'Pro' : 'Free'),
        fact('Joined', formatWhen(user.createdAt)),
        fact(
          'Last sign in',
          user.lastSignInAt == null ? 'Never' : formatWhen(user.lastSignInAt!),
        ),
        fact('Reports', '${user.reportCount}'),
        const SizedBox(height: 24),
        Text('Groups', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ...groups.when(
          loading: () => const [
            Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (error, _) => [const Text('Could not load their groups.')],
          data: (groups) => groups.isEmpty
              ? [const Text('Not in any group.')]
              : [
                  for (final group in groups)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${group.role.label} · ${group.visibility.label} · '
                        '${group.memberCount} members',
                      ),
                    ),
                ],
        ),
      ],
    );
  }
}
