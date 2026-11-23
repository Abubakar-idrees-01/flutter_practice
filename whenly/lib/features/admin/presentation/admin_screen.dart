import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_background.dart';
import '../../profile/data/profile_repository.dart';
import 'announcements_tab.dart';
import 'banned_tab.dart';
import 'groups_tab.dart';
import 'reports_tab.dart';
import 'users_tab.dart';

/// Staff-only tools. The server rejects every request from these tabs for
/// accounts that are not staff, whatever the app shows.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final superAdmin =
        ref.watch(myProfileProvider).value?.isSuperAdmin ?? false;
    final tabs = <(String, Widget)>[
      ('Reports', const ReportsTab()),
      ('Users', const UsersTab()),
      ('Groups', const GroupsTab()),
      ('Banned', const BannedTab()),
      if (superAdmin) ...[
        ('Announce', const AnnouncementsTab()),
        ('History', const HistoryTab()),
      ],
    ];

    return DefaultTabController(
      length: tabs.length,
      child: AppScaffold(
        appBar: AppBar(
          title: const Text('Admin'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final (label, _) in tabs) Tab(text: label)],
          ),
        ),
        body: TabBarView(children: [for (final (_, tab) in tabs) tab]),
      ),
    );
  }
}
