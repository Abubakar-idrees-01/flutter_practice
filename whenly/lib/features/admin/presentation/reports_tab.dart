import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/admin_repository.dart';
import '../data/report_category.dart';
import 'admin_widgets.dart';

enum _About { all, groups, members }

/// Report cases: one card per reported group or member, most important first,
/// with filters by what, how important and what type.
class ReportsTab extends ConsumerStatefulWidget {
  const ReportsTab({super.key});

  @override
  ConsumerState<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends ConsumerState<ReportsTab> {
  bool _open = true;
  _About _about = _About.all;
  ReportPriority? _priority;
  ReportCategory? _category;

  bool _matches(ReportCase c) =>
      switch (_about) {
        _About.all => true,
        _About.groups => !c.isAboutMember,
        _About.members => c.isAboutMember,
      } &&
      (_priority == null || c.priority == _priority) &&
      (_category == null || c.categories.contains(_category));

  bool get _filtered =>
      _about != _About.all || _priority != null || _category != null;

  @override
  Widget build(BuildContext context) {
    final cases = ref.watch(reportCasesProvider(_open));
    final shown = cases.whenData((all) => all.where(_matches).toList());

    return AdminAsyncList<ReportCase>(
      value: shown,
      onRefresh: () async {
        ref.invalidate(adminStatsProvider);
        ref.invalidate(reportCasesProvider(_open));
        await ref.read(reportCasesProvider(_open).future);
      },
      emptyArt: _open ? Art.sparkles : Art.clipboard,
      emptyTitle: _filtered
          ? 'Nothing matches these filters'
          : _open
          ? 'No open reports'
          : 'Nothing closed yet',
      header: [
        if (_open) ...[const _Stats(), const SizedBox(height: 16)],
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: true,
                label: Text(_count('Open', cases, _open)),
              ),
              ButtonSegment(
                value: false,
                label: Text(_count('Closed', cases, !_open)),
              ),
            ],
            selected: {_open},
            onSelectionChanged: (selection) =>
                setState(() => _open = selection.first),
          ),
        ),
        const SizedBox(height: 12),
        _filters(context),
        const SizedBox(height: 12),
      ],
      itemBuilder: (reportCase) => _CaseCard(reportCase, open: _open),
    );
  }

  String _count(String label, AsyncValue<List<ReportCase>> cases, bool mine) {
    final n = mine ? cases.value?.length : null;
    return n == null ? label : '$label ($n)';
  }

  Widget _filters(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final about in _About.values) ...[
                ChoiceChip(
                  label: Text(switch (about) {
                    _About.all => 'All',
                    _About.groups => 'Groups',
                    _About.members => 'Members',
                  }),
                  selected: _about == about,
                  onSelected: (_) => setState(() => _about = about),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final priority in ReportPriority.values) ...[
                FilterChip(
                  avatar: Icon(
                    Icons.circle,
                    size: 12,
                    color: priority.color(scheme),
                  ),
                  label: Text(priority.label),
                  selected: _priority == priority,
                  onSelected: (on) =>
                      setState(() => _priority = on ? priority : null),
                ),
                const SizedBox(width: 8),
              ],
              PopupMenuButton<ReportCategory?>(
                tooltip: 'Report type',
                onSelected: (category) => setState(() => _category = category),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: null, child: Text('All types')),
                  for (final category in ReportCategory.values)
                    PopupMenuItem(value: category, child: Text(category.label)),
                ],
                child: Chip(
                  avatar: const Icon(Icons.filter_list_rounded, size: 18),
                  label: Text(_category?.label ?? 'All types'),
                ),
              ),
            ],
          ),
        ),
      ],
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
              tile('Tasks', stats.tasks),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              tile('Phones', stats.phones),
              tile('Open reports', stats.openReports),
              tile('Banned', stats.banned),
              const Spacer(),
            ],
          ),
        ],
      ),
    );
  }
}

class _CaseCard extends ConsumerWidget {
  const _CaseCard(this.reportCase, {required this.open});

  final ReportCase reportCase;
  final bool open;

  String get _who => reportCase.isAboutMember
      ? (reportCase.reportedUserName ?? 'this member')
      : (reportCase.ownerName == null
            ? 'the group owner'
            : '${reportCase.ownerName} (the owner)');

  Future<void> _dismiss(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Dismiss ${_plural(reportCase.reportCount, 'report')}?',
      message: 'Nothing happens to the group or the member.',
      confirmLabel: 'Dismiss',
    );
    if (!confirmed || !context.mounted) return;
    await runStaffAction(
      context,
      () => ref
          .read(adminRepositoryProvider)
          .act(reportCase.reportId, ReportAction.dismiss),
      done: 'Dismissed',
      refresh: () => refreshAdmin(ref),
    );
  }

  Future<void> _warn(BuildContext context, WidgetRef ref) async {
    final result = await showStaffDialog(
      context,
      title: 'Warn $_who',
      intro:
          'They get a message saying what they were reported for, and '
          'that their account will be banned if it continues. They are not '
          'told who reported them. The case stays open.',
      banQuestion: 'If it continues, ban them for',
      textLabel: 'Note to them (optional)',
      confirmLabel: 'Send warning',
      destructive: false,
    );
    if (result == null || !context.mounted) return;
    await runStaffAction(
      context,
      () => ref
          .read(adminRepositoryProvider)
          .act(
            reportCase.reportId,
            ReportAction.warn,
            banDays: result.banDays,
            note: result.text,
          ),
      done: 'Warning sent',
      refresh: () => refreshAdmin(ref),
    );
  }

  Future<void> _ban(BuildContext context, WidgetRef ref) async {
    final result = await showStaffDialog(
      context,
      title: 'Ban $_who?',
      intro:
          'Their account cannot sign in until the ban ends. The reason '
          'saved is the report types; you can add a note.',
      banQuestion: 'Ban for',
      textLabel: 'Note (optional)',
      confirmLabel: 'Ban account',
    );
    if (result == null || !context.mounted) return;
    await runStaffAction(
      context,
      () => ref
          .read(adminRepositoryProvider)
          .act(
            reportCase.reportId,
            ReportAction.ban,
            banDays: result.banDays,
            note: result.text,
          ),
      done: 'Account banned',
      refresh: () => refreshAdmin(ref),
    );
  }

  Future<void> _deleteGroup(BuildContext context, WidgetRef ref) async {
    final result = await showStaffDialog(
      context,
      title: 'Delete "${reportCase.groupName}"?',
      intro:
          'The group, its tasks and comments are removed for all '
          '${reportCase.memberCount} members. The owner is told why. '
          'This cannot be undone.',
      textLabel: 'Note to the owner (optional)',
      confirmLabel: 'Delete group',
    );
    if (result == null || !context.mounted) return;
    await runStaffAction(
      context,
      () => ref
          .read(adminRepositoryProvider)
          .act(
            reportCase.reportId,
            ReportAction.deleteGroup,
            note: result.text,
          ),
      done: 'Group deleted',
      refresh: () => refreshAdmin(ref),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final c = reportCase;
    final priorityColor = c.priority.color(scheme);

    return SoftCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: priorityColor, width: 5)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (open)
                      Pill(
                        '${c.priority.label} importance',
                        color: priorityColor,
                        icon: Icons.flag_rounded,
                      ),
                    Pill(
                      c.isAboutMember ? 'Member' : 'Group',
                      icon: c.isAboutMember
                          ? Icons.person_rounded
                          : Icons.groups_rounded,
                    ),
                    Pill(
                      '${_plural(c.reportCount, 'report')} · '
                      '${_plural(c.reporterCount, 'person', 'people')}',
                      icon: Icons.report_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  c.isAboutMember
                      ? (c.reportedUserName ?? 'Deleted account')
                      : c.groupName,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (c.isAboutMember) 'in ${c.groupName}',
                    if (c.groupId == null)
                      'group deleted'
                    else
                      '${c.memberCount} members',
                    if (!c.isAboutMember && c.ownerName != null)
                      'owner ${c.ownerName}',
                    'last report ${formatWhen(c.lastAt)}',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final category in c.categories)
                      Pill(
                        category.label,
                        color: category.priority.color(scheme),
                      ),
                  ],
                ),
                if (c.warnedAt != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Warned ${formatWhen(c.warnedAt!)}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ],
                if (!open && c.resolution != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    [
                      c.resolution!,
                      if (c.resolvedAt != null) formatWhen(c.resolvedAt!),
                    ].join(' · '),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ],
                Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    title: Text(
                      c.reportCount == 1
                          ? 'See the report'
                          : 'See all ${c.reportCount} reports',
                      style: theme.textTheme.labelLarge,
                    ),
                    children: [
                      for (final report in c.reports) _ReportLine(report),
                    ],
                  ),
                ),
                if (open)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ActionButton(
                        'Dismiss',
                        onPressed: () => _dismiss(context, ref),
                      ),
                      _ActionButton(
                        'Warn',
                        onPressed: () => _warn(context, ref),
                      ),
                      _ActionButton(
                        'Ban',
                        danger: true,
                        onPressed: () => _ban(context, ref),
                      ),
                      // A member's misconduct is never a reason to remove the
                      // whole group, so only group cases offer this.
                      if (!c.isAboutMember && c.groupId != null)
                        _ActionButton(
                          'Delete group',
                          danger: true,
                          onPressed: () => _deleteGroup(context, ref),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton(
    this.label, {
    required this.onPressed,
    this.danger = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        visualDensity: VisualDensity.compact,
        foregroundColor: danger ? Theme.of(context).colorScheme.error : null,
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

class _ReportLine extends StatelessWidget {
  const _ReportLine(this.report);

  final CaseReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(report.reason),
          Text(
            '${report.reporterName ?? 'A deleted account'} · '
            '${formatWhen(report.createdAt)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

String _plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';
