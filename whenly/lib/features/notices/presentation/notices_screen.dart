import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/notices_repository.dart';

/// Messages from the Whenly team. Opening the screen marks them as read.
class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});

  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  /// The notices that were unread when the screen opened. They keep their
  /// "New" label for this visit, after the server has marked them read.
  Set<int>? _fresh;

  Future<void> _markSeen() async {
    try {
      await ref.read(noticesRepositoryProvider).markSeen();
      if (mounted) ref.invalidate(myNoticesProvider);
    } catch (_) {
      // Only the unread badge depends on this.
    }
  }

  void _remember(List<Notice> notices) {
    if (_fresh != null) return;
    _fresh = {
      for (final notice in notices)
        if (notice.unread) notice.id,
    };
    if (_fresh!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _markSeen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final notices = ref.watch(myNoticesProvider);

    return AppScaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myNoticesProvider.future),
        child: notices.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => EmptyState(
            art: Art.cloud,
            title: 'Could not load messages',
            message: friendlyError(error),
            action: OutlinedButton(
              onPressed: () => ref.invalidate(myNoticesProvider),
              child: const Text('Try again'),
            ),
          ),
          data: (notices) {
            _remember(notices);
            return notices.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 80),
                      EmptyState(
                        art: Art.envelope,
                        title: 'No messages',
                        message: 'News and notes from the Whenly team will show here.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: notices.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, index) => NoticeCard(
                      notices[index],
                      isNew: _fresh!.contains(notices[index].id),
                    ),
                  );
          },
        ),
      ),
    );
  }
}

class NoticeCard extends StatelessWidget {
  const NoticeCard(this.notice, {super.key, this.isNew = false});

  final Notice notice;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final warning = notice.kind == NoticeKind.warning;
    final (icon, label) = switch (notice.kind) {
      NoticeKind.warning => (Icons.warning_amber_rounded, 'Warning'),
      NoticeKind.announcement => (Icons.campaign_rounded, 'Announcement'),
      NoticeKind.info => (Icons.info_outline_rounded, 'Note'),
    };
    final accent = warning ? scheme.error : scheme.primary;

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(color: accent),
              ),
              const Spacer(),
              if (isNew)
                Badge(
                  label: const Text('New'),
                  backgroundColor: accent,
                  textColor: Colors.white,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(notice.title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            formatWhen(notice.createdAt),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(notice.body),
        ],
      ),
    );
  }
}
