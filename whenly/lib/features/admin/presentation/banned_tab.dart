import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/admin_repository.dart';
import 'admin_widgets.dart';

/// Everyone banned right now, why, by whom and until when.
class BannedTab extends ConsumerWidget {
  const BannedTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AdminAsyncList<BannedAccount>(
      value: ref.watch(bannedAccountsProvider),
      onRefresh: () => ref.refresh(bannedAccountsProvider.future),
      emptyArt: Art.party,
      emptyTitle: 'Nobody is banned',
      itemBuilder: (ban) => _BanCard(ban),
    );
  }
}

class _BanCard extends ConsumerWidget {
  const _BanCard(this.ban);

  final BannedAccount ban;

  String get _name => ban.fullName.isEmpty ? 'No name' : ban.fullName;

  Future<void> _unban(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Unban $_name?'),
        content: const Text(
          'They can sign in again straight away and get a message that the '
          'ban was lifted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Unban'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await runStaffAction(
      context,
      () => ref.read(adminRepositoryProvider).unbanUser(ban.userId),
      done: '$_name can sign in again',
      refresh: () => refreshAdmin(ref),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      ban.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
                onPressed: () => _unban(context, ref),
                child: const Text('Unban'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Pill(
            ban.bannedUntil == null
                ? 'Banned forever'
                : 'Banned ${banEndLabel(ban.bannedUntil)}',
            color: scheme.error,
            icon: Icons.block_rounded,
          ),
          const SizedBox(height: 8),
          Text(ban.reason),
          const SizedBox(height: 4),
          Text(
            [
              if (ban.bannedByName != null) 'by ${ban.bannedByName}',
              formatWhen(ban.createdAt),
            ].join(' · '),
            style: muted,
          ),
        ],
      ),
    );
  }
}
