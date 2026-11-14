import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_widgets.dart';
import 'join_dialogs.dart';
import 'report_dialog.dart';

class FindGroupsScreen extends ConsumerStatefulWidget {
  const FindGroupsScreen({super.key});

  @override
  ConsumerState<FindGroupsScreen> createState() => _FindGroupsScreenState();
}

class _FindGroupsScreenState extends ConsumerState<FindGroupsScreen> {
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  // Wait until typing pauses so we do not search on every key press.
  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(groupSearchProvider(_query));

    return AppScaffold(
      appBar: AppBar(title: const Text('Find a group')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              decoration: const InputDecoration(
                hintText: 'Search by group name',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: results.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => EmptyState(
                art: Art.cloud,
                title: 'Search failed',
                message: friendlyError(error),
              ),
              data: (groups) {
                if (groups.isEmpty) {
                  return const EmptyState(
                    art: Art.search,
                    title: 'No groups found',
                    message:
                        'Hidden groups never show here. '
                        'Ask the owner for an invite code.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: groups.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      _ResultTile(group: groups[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultTile extends ConsumerWidget {
  const _ResultTile({required this.group});

  final GroupSearchResult group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = group.memberCount;
    final details = [
      group.visibility.label,
      '$members ${members == 1 ? 'member' : 'members'}',
      if (group.description.isNotEmpty) group.description,
    ].join(' · ');
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 0, 12),
      child: Row(
        children: [
          Art3D(visibilityArt(group.visibility), size: 42),
          const SizedBox(width: 12),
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
                  details,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              minimumSize: const Size(72, 40),
              elevation: 0,
            ),
            onPressed: () => joinFoundGroup(context, ref, group),
            child: const Text('Join'),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            padding: EdgeInsets.zero,
            onSelected: (_) => showReportDialog(
              context,
              ref,
              groupId: group.id,
              subject: '"${group.name}"',
            ),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'report', child: Text('Report group')),
            ],
          ),
        ],
      ),
    );
  }
}
