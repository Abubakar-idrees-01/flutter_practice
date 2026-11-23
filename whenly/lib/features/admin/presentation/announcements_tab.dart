import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/admin_repository.dart';
import 'admin_widgets.dart';

/// Super admin only: write a message to every user, and see past ones.
class AnnouncementsTab extends ConsumerWidget {
  const AnnouncementsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AdminAsyncList<Announcement>(
      value: ref.watch(announcementsProvider),
      onRefresh: () => ref.refresh(announcementsProvider.future),
      emptyArt: Art.envelope,
      emptyTitle: 'No announcements yet',
      header: [
        const _Composer(),
        const SizedBox(height: 24),
        Text('Sent', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
      ],
      itemBuilder: (announcement) => _AnnouncementCard(announcement),
    );
  }
}

class _Composer extends ConsumerStatefulWidget {
  const _Composer();

  @override
  ConsumerState<_Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<_Composer> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
    _body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _ready =>
      !_sending &&
      _title.text.trim().length >= 3 &&
      _body.text.trim().length >= 3;

  Future<void> _send() async {
    final title = _title.text.trim();
    final body = _body.text.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send to everyone?'),
        content: Text(
          'Every Whenly user gets "$title" as a notification and in their '
          'Messages. It cannot be taken back.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _sending = true);
    try {
      final reach = await ref
          .read(adminRepositoryProvider)
          .sendAnnouncement(title, body);
      _title.clear();
      _body.clear();
      ref
        ..invalidate(announcementsProvider)
        ..invalidate(adminLogProvider);
      if (mounted) {
        showMessage(
          context,
          'Sent. $reach ${reach == 1 ? 'person gets' : 'people get'} it as a '
          'notification; everyone sees it in Messages.',
        );
      }
    } catch (error) {
      if (mounted) showMessage(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('New announcement', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'For news like updates or planned downtime. At most 5 a day.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _body,
            maxLength: 1000,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Message',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _ready ? _send : null,
            icon: _sending
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.campaign_rounded),
            label: const Text('Send to everyone'),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard(this.announcement);

  final Announcement announcement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(announcement.title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(announcement.body),
          const SizedBox(height: 6),
          Text(
            [
              if (announcement.sentByName != null)
                'by ${announcement.sentByName}',
              formatWhen(announcement.createdAt),
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Super admin only: what staff, and the automatic rules, did.
class HistoryTab extends ConsumerWidget {
  const HistoryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AdminAsyncList<AdminLogEntry>(
      value: ref.watch(adminLogProvider),
      onRefresh: () => ref.refresh(adminLogProvider.future),
      emptyArt: Art.clipboard,
      emptyTitle: 'Nothing has happened yet',
      itemBuilder: (entry) => _LogCard(entry),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard(this.entry);

  final AdminLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, color) = switch (entry.action) {
      'ban' || 'delete_group' => (Icons.block_rounded, scheme.error),
      'warn' => (Icons.warning_amber_rounded, const Color(0xFFE8890C)),
      'unban' => (Icons.lock_open_rounded, const Color(0xFF2E9E5B)),
      'announce' => (Icons.campaign_rounded, scheme.primary),
      'role' => (Icons.shield_outlined, scheme.primary),
      _ => (Icons.check_circle_outline_rounded, scheme.onSurfaceVariant),
    };
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.summary),
                const SizedBox(height: 4),
                Text(
                  '${entry.actorName ?? 'Automatic'} · '
                  '${formatWhen(entry.createdAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
