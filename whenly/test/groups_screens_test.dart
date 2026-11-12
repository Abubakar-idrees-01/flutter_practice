import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/core/supabase/supabase_providers.dart';
import 'package:whenly/core/theme/app_theme.dart';
import 'package:whenly/features/groups/data/group_models.dart';
import 'package:whenly/features/groups/data/group_repository.dart';
import 'package:whenly/features/groups/presentation/create_group_screen.dart';
import 'package:whenly/features/groups/presentation/find_groups_screen.dart';
import 'package:whenly/features/groups/presentation/group_detail_screen.dart';
import 'package:whenly/features/groups/presentation/group_settings_screen.dart';
import 'package:whenly/features/groups/presentation/my_groups_screen.dart';

const _owned = GroupSummary(
  id: 'g1',
  name: 'BS Data Science Semester 5 with a very long group name',
  description: 'Class group',
  visibility: GroupVisibility.private,
  membersCanCreateTasks: false,
  myRole: GroupRole.owner,
  memberCount: 42,
  openTaskCount: 3,
);

const _joined = GroupSummary(
  id: 'g2',
  name: 'Family',
  description: '',
  visibility: GroupVisibility.hidden,
  membersCanCreateTasks: true,
  myRole: GroupRole.member,
  memberCount: 1,
  openTaskCount: 0,
);

Future<void> _pump(WidgetTester tester, Widget screen) async {
  // A small phone, so overflow bugs show up as test failures.
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWithValue(null),
      myGroupsProvider.overrideWith((ref) async => const [_owned, _joined]),
      groupMembersProvider.overrideWith((ref, id) async => const [
            GroupMember(userId: 'u1', fullName: 'Ali', role: GroupRole.owner),
            GroupMember(
              userId: 'u2',
              fullName: 'Sara With A Really Long Name That Keeps Going On',
              role: GroupRole.viewer,
            ),
          ]),
      groupSearchProvider.overrideWith((ref, query) async => const [
            GroupSearchResult(
              id: 'g3',
              name: 'Trip to Hunza with all the university friends',
              description: 'Planning the summer trip, budget and bookings',
              visibility: GroupVisibility.public,
              memberCount: 7,
            ),
          ]),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: screen),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('my groups lists groups with role and counts', (tester) async {
    await _pump(tester, const MyGroupsScreen());
    expect(find.text('Family'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.text('42 members · 3 to do'), findsOneWidget);
    expect(find.text('1 member · nothing to do'), findsOneWidget);
  });

  testWidgets('create group asks for a password only when private',
      (tester) async {
    await _pump(tester, const CreateGroupScreen());
    expect(find.text('Group password'), findsOneWidget);

    await tester.tap(find.text('Hidden'));
    await tester.pumpAndSettle();
    expect(find.text('Group password'), findsNothing);

    await tester.tap(find.text('Private'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create group'));
    await tester.tap(find.text('Create group'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a group name'), findsOneWidget);
    expect(find.text('Use at least 6 characters'), findsOneWidget);
  });

  testWidgets('find groups shows results with a join button', (tester) async {
    await _pump(tester, const FindGroupsScreen());
    expect(find.text('Join'), findsOneWidget);
  });

  testWidgets('owner sees invite and members on the group page',
      (tester) async {
    await _pump(tester, const GroupDetailScreen(groupId: 'g1'));
    expect(find.byTooltip('Invite people'), findsOneWidget);

    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Viewer'), findsOneWidget);
  });

  testWidgets('plain member does not see invite', (tester) async {
    await _pump(tester, const GroupDetailScreen(groupId: 'g2'));
    expect(find.byTooltip('Invite people'), findsNothing);
  });

  testWidgets('unknown group shows not available', (tester) async {
    await _pump(tester, const GroupDetailScreen(groupId: 'nope'));
    expect(find.text('Group not available'), findsOneWidget);
  });

  testWidgets('settings keeps the password optional for a private group',
      (tester) async {
    await _pump(tester, const GroupSettingsScreen(groupId: 'g1'));
    expect(find.text('New group password'), findsOneWidget);
    expect(find.text('Leave empty to keep the current password'),
        findsOneWidget);
  });
}
