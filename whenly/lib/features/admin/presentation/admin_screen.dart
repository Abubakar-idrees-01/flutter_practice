import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/admin_repository.dart';

/// Staff-only: app numbers and the reports waiting for review. The server
/// rejects every request from this screen for non-staff accounts.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: AppScaffold(
        appBar: AppBar(
          title: const Text('Admin'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Open reports'),
              Tab(text: 'Closed'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _ReportList(status: 'open'),
            _ReportList(status: 'resolved'),
          ],
        ),
      ),
    );
  }
}

class _ReportList extends ConsumerWidget {
  const _ReportList({required this.status});

  final String status;

  bool get _open => status == 'open';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(reportsProvider(status));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(adminStatsProvider);
        ref.invalidate(reportsProvider(status));
        await ref.read(reportsProvider(status).future);
      },
      child: reports.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          art: Art.lock,
          title: 'Could not load reports',
          message: friendlyError(error),
        ),
        data: (reports) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (_open) ...[const _Stats(), const SizedBox(height: 16)],
            if (reports.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: EmptyState(
                  art: _open ? Art.sparkles : Art.clipboard,
                  title: _open ? 'No open reports' : 'Nothing closed yet',
                ),
              )
            else
              for (final report in reports) ...[
                _ReportCard(report: report, open: _open),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _Stats extends ConsumerWidget {
  const _Stats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stats = ref.watch(adminStatsProvider).value;
    if (stats == null) return const SizedBox.shrink();

    Widget tile(String label, int value) => Expanded(
      child: Column(
        children: [
          Text('$value', style: theme.textTheme.titleLarge),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    return SoftCard(
      child: Column(
        children: [
          Row(
            children: [
              tile('Users', stats.users),
              tile('New this week', stats.newUsers),
              tile('Groups', stats.groups),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              tile('Tasks', stats.tasks),
              tile('Phones', stats.phones),
              tile('Open reports', stats.openReports),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends ConsumerWidget {
  const _ReportCard({required this.report, required this.open});

  final Report report;
  final bool open;

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    ReportAction action, {
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final confirmed = await confirmAction(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
    );
    if (!confirmed) return;
    try {
      await ref.read(adminRepositoryProvider).resolve(report.id, action);
      ref.invalidate(reportsProvider);
      ref.invalidate(adminStatsProvider);
    } catch (error) {
      if (context.mounted) showMessage(context, friendlyError(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final banTarget = report.isAboutMember
        ? (report.reportedUserName ?? 'this member')
        : 'the group owner';

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            report.isAboutMember
                ? 'Member: ${report.reportedUserName ?? 'deleted account'}'
                : 'Group: ${report.groupName}',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (report.isAboutMember) 'in ${report.groupName}',
              if (report.groupId == null)
                'group deleted'
              else
                '${report.memberCount} members',
              'reported by ${report.reporterName ?? 'a deleted account'}',
              formatWhen(report.createdAt),
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 10),
          Text(report.reason),
          if (!open && report.resolution != null) ...[
            const SizedBox(height: 10),
            Text(
              report.resolution!,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ],
          if (open) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton(
                  onPressed: () => _act(
                    context,
                    ref,
                    ReportAction.dismiss,
                    title: 'Dismiss this report?',
                    message: 'Nothing happens to the group or the member.',
                    confirmLabel: 'Dismiss',
                  ),
                  child: const Text('Dismiss'),
                ),
                if (report.groupId != null)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    onPressed: () => _act(
                      context,
                      ref,
                      ReportAction.deleteGroup,
                      title: 'Delete "${report.groupName}"?',
                      message:
                          'The group, its tasks and comments are removed for '
                          'all ${report.memberCount} members. '
                          'This cannot be undone.',
                      confirmLabel: 'Delete group',
                    ),
                    child: const Text('Delete group'),
                  ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () => _act(
                    context,
                    ref,
                    ReportAction.banUser,
                    title: 'Ban $banTarget?',
                    message:
                        'Their account can no longer sign in to Whenly. '
                        'Only use this for clear abuse.',
                    confirmLabel: 'Ban account',
                  ),
                  child: const Text('Ban account'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
