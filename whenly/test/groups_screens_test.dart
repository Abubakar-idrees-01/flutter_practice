import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/features/groups/presentation/create_group_screen.dart';
import 'package:whenly/features/groups/presentation/find_groups_screen.dart';
import 'package:whenly/features/groups/presentation/group_detail_screen.dart';
import 'package:whenly/features/groups/presentation/group_settings_screen.dart';
import 'package:whenly/features/groups/presentation/my_groups_screen.dart';

import 'support.dart';

void main() {
  testWidgets('my groups lists groups with role and counts', (tester) async {
    await pumpScreen(tester, const MyGroupsScreen());
    expect(find.text('Family'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.text('42 members · 3 to do'), findsOneWidget);
    expect(find.text('1 member · nothing to do'), findsOneWidget);
  });

  testWidgets('create group asks for a password only when private', (
    tester,
  ) async {
    await pumpScreen(tester, const CreateGroupScreen());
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
    await pumpScreen(tester, const FindGroupsScreen());
    expect(find.text('Join'), findsOneWidget);
  });

  testWidgets('owner sees invite and members on the group page', (
    tester,
  ) async {
    await pumpScreen(tester, const GroupDetailScreen(groupId: 'g1'));
    expect(find.byTooltip('Invite people'), findsOneWidget);

    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Viewer'), findsOneWidget);
  });

  testWidgets('plain member does not see invite', (tester) async {
    await pumpScreen(tester, const GroupDetailScreen(groupId: 'g2'));
    expect(find.byTooltip('Invite people'), findsNothing);
  });

  testWidgets('unknown group shows not available', (tester) async {
    await pumpScreen(tester, const GroupDetailScreen(groupId: 'nope'));
    expect(find.text('Group not available'), findsOneWidget);
  });

  testWidgets('settings keeps the password optional for a private group', (
    tester,
  ) async {
    await pumpScreen(tester, const GroupSettingsScreen(groupId: 'g1'));
    expect(find.text('New group password'), findsOneWidget);
    expect(
      find.text('Leave empty to keep the current password'),
      findsOneWidget,
    );
  });
}
