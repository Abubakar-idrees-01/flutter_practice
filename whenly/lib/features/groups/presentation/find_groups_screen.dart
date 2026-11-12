import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/feedback.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_widgets.dart';
import 'join_dialogs.dart';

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

    return Scaffold(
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
                icon: Icons.cloud_off_outlined,
                title: 'Search failed',
                message: friendlyError(error),
              ),
              data: (groups) {
                if (groups.isEmpty) {
                  return const EmptyState(
                    icon: Icons.search_off,
                    title: 'No groups found',
                    message:
                        'Hidden groups never show here. '
                        'Ask the owner for an invite code.',
                  );
                }
                return ListView.builder(
                  itemCount: groups.length,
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
    return ListTile(
      leading: CircleAvatar(child: Icon(visibilityIcon(group.visibility))),
      title: Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(details, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: FilledButton.tonal(
        style: FilledButton.styleFrom(minimumSize: const Size(72, 40)),
        onPressed: () => joinFoundGroup(context, ref, group),
        child: const Text('Join'),
      ),
    );
  }
}
