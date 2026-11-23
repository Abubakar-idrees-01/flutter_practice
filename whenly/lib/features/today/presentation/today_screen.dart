import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../../notices/data/notices_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../../tasks/data/task_models.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/presentation/task_card.dart';

enum _Filter { todo, overdue, done }

/// The dashboard: the signed-in user's tasks across every group.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  _Filter _filter = _Filter.todo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tasks = ref.watch(myTasksProvider);
    final name = ref.watch(myProfileProvider).value?.fullName ?? '';
    final firstName = name.trim().split(' ').first;

    return AppScaffold(
      background: false,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () {
            ref.invalidate(myNoticesProvider);
            return ref.refresh(myTasksProvider.future);
          },
          child: tasks.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => EmptyState(
              art: Art.cloud,
              title: 'Could not load your tasks',
              message: friendlyError(error),
              action: OutlinedButton(
                onPressed: () => ref.invalidate(myTasksProvider),
                child: const Text('Try again'),
              ),
            ),
            data: (tasks) {
              final now = DateTime.now();
              final overdue = [
                for (final t in tasks)
                  if (t.status(now) == TaskStatus.overdue) t,
              ];
              final done = [
                for (final t in tasks)
                  if (t.isDone) t,
              ];
              final open = sortOpenTasks(tasks.where((t) => !t.isDone), now);
              final shown = switch (_filter) {
                _Filter.todo => open,
                _Filter.overdue => sortOpenTasks(overdue, now),
                _Filter.done => done,
              };

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          firstName.isEmpty ? 'Hello!' : 'Hello, $firstName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      const _MessagesButton(),
                      const Art3D(Art.wave, size: 40),
                    ],
                  ),
                  const _WarningBanner(),
                  const SizedBox(height: 16),
                  _Hero(openCount: open.length, overdueCount: overdue.length),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _StatTile(
                        art: Art.clipboard,
                        count: open.length,
                        label: 'To do',
                        selected: _filter == _Filter.todo,
                        onTap: () => setState(() => _filter = _Filter.todo),
                      ),
                      const SizedBox(width: 12),
                      _StatTile(
                        art: Art.fire,
                        count: overdue.length,
                        label: 'Overdue',
                        selected: _filter == _Filter.overdue,
                        onTap: () => setState(() => _filter = _Filter.overdue),
                      ),
                      const SizedBox(width: 12),
                      _StatTile(
                        art: Art.trophy,
                        count: done.length,
                        label: 'Done',
                        selected: _filter == _Filter.done,
                        onTap: () => setState(() => _filter = _Filter.done),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: switch (_filter) {
                        _Filter.todo => const EmptyState(
                          art: Art.party,
                          title: 'All caught up',
                          message: 'New tasks from your groups will show here.',
                        ),
                        _Filter.overdue => const EmptyState(
                          art: Art.sparkles,
                          title: 'Nothing overdue',
                          message: 'You are on time with everything.',
                        ),
                        _Filter.done => const EmptyState(
                          art: Art.rocket,
                          title: 'Nothing done yet',
                          message: 'Tasks you finish will show here.',
                        ),
                      },
                    )
                  else
                    for (final task in shown) ...[
                      TaskCard(task, showGroup: true),
                      const SizedBox(height: 12),
                    ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Bell with the number of unread messages from the Whenly team.
class _MessagesButton extends ConsumerWidget {
  const _MessagesButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread =
        ref.watch(myNoticesProvider).value?.where((n) => n.unread).length ?? 0;
    return IconButton(
      tooltip: unread == 0 ? 'Messages' : '$unread new messages',
      onPressed: () => context.push('/notices'),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

/// A warning the user has not read yet stays at the top of Today.
class _WarningBanner extends ConsumerWidget {
  const _WarningBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notices = ref.watch(myNoticesProvider).value ?? const [];
    final warning = notices
        .where((n) => n.unread && n.kind == NoticeKind.warning)
        .firstOrNull;
    if (warning == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Material(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.push('/notices'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: scheme.error),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        warning.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                      ),
                      Text(
                        'Tap to read the warning from the Whenly team',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onErrorContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.openCount, required this.overdueCount});

  final int openCount;
  final int overdueCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headline = switch (openCount) {
      0 => 'You have nothing to do',
      1 => 'You have 1 task to do',
      _ => 'You have $openCount tasks to do',
    };
    final detail = overdueCount == 0
        ? 'Nothing is overdue. Nice work.'
        : '$overdueCount overdue. Start with those.';
    return SoftCard(
      gradient: AppColors.brandGradient,
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 20, 12, 20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  detail,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Art3D(openCount == 0 ? Art.trophy : Art.bell, size: 84),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.art,
    required this.count,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Art art;
  final int count;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: '$count $label',
        child: SoftCard(
          onTap: onTap,
          radius: 22,
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          child: Column(
            children: [
              Art3D(art, size: 38),
              const SizedBox(height: 6),
              Text('$count', style: theme.textTheme.titleLarge),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 4,
                width: selected ? 28 : 0,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
