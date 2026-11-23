import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/features/admin/presentation/admin_screen.dart';
import 'package:whenly/features/groups/presentation/group_detail_screen.dart';
import 'package:whenly/features/groups/presentation/my_groups_screen.dart';
import 'package:whenly/features/profile/presentation/profile_screen.dart';
import 'package:whenly/features/tasks/presentation/task_detail_screen.dart';

import 'support.dart';

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('owner sees the Activity tab and the blocked list', (
    tester,
  ) async {
    await pumpScreen(tester, const GroupDetailScreen(groupId: 'g1'));
    expect(find.text('Activity'), findsOneWidget);

    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.text('Blocked (1)'), findsOneWidget);
    expect(find.text('Unblock'), findsOneWidget);

    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(find.text('Sara joined'), findsOneWidget);
  });

  testWidgets('plain member gets no Activity tab or blocked list', (
    tester,
  ) async {
    await pumpScreen(tester, const GroupDetailScreen(groupId: 'g2'));
    expect(find.text('Activity'), findsNothing);
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Blocked'), findsNothing);
  });

  testWidgets('owner can remove, block or report a member', (tester) async {
    await pumpScreen(tester, const GroupDetailScreen(groupId: 'g1'));
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Sara With'));
    await tester.pumpAndSettle();
    expect(find.text('Remove from group'), findsOneWidget);
    expect(find.text('Remove and block'), findsOneWidget);
    expect(find.text('Report to Whenly'), findsOneWidget);
  });

  testWidgets('a member can report the group, with a reason', (tester) async {
    await pumpScreen(tester, const GroupDetailScreen(groupId: 'g2'));
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Leave group'), findsOneWidget);
    await tester.tap(find.text('Report group'));
    await tester.pumpAndSettle();
    expect(find.text('Spam or advertising'), findsOneWidget);
    expect(find.text('Harassment or hate'), findsOneWidget);
    expect(find.text('Report'), findsOneWidget);
  });

  testWidgets('add-group sheet offers QR scanning', (tester) async {
    await pumpScreen(tester, const MyGroupsScreen());
    await tester.tap(find.text('Add group'));
    await tester.pumpAndSettle();
    expect(find.text('Scan a QR code'), findsOneWidget);
    expect(find.text('Join with invite code'), findsOneWidget);
  });

  testWidgets('task page shows comments and a box to write one', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const TaskDetailScreen(taskId: 'a'),
      tasks: [task(id: 'a')],
    );
    await scrollTo(tester, find.text('Write a comment'));
    expect(
      find.text('I uploaded mine, the portal is slow today.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Send comment'), findsOneWidget);
    // An admin may delete anyone's comment.
    expect(find.byTooltip('Delete comment'), findsOneWidget);
  });

  testWidgets('a member cannot delete someone else\'s comment', (tester) async {
    await pumpScreen(
      tester,
      const TaskDetailScreen(taskId: 'a'),
      tasks: [task(id: 'a', canManage: false, canEdit: false)],
    );
    await scrollTo(tester, find.text('Write a comment'));
    expect(find.byTooltip('Delete comment'), findsNothing);
  });

  testWidgets('delete account needs the word DELETE', (tester) async {
    await pumpScreen(tester, const ProfileScreen());
    expect(find.text('Admin'), findsNothing);
    await scrollTo(tester, find.text('Delete my account'));
    await tester.tap(find.text('Delete my account'));
    await tester.pumpAndSettle();

    TextButton confirm() => tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Delete account'),
    );
    expect(confirm().onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'delete');
    await tester.pump();
    expect(confirm().onPressed, isNotNull);
  });

  testWidgets('staff see the Admin entry', (tester) async {
    await pumpScreen(tester, const ProfileScreen(), staff: true);
    await scrollTo(tester, find.text('Admin'));
  });

  testWidgets('admin reports show cases, importance and actions', (
    tester,
  ) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('Open (2)'), findsOneWidget);
    await scrollTo(tester, find.text('Low importance'));
    // The high importance case comes first.
    final labels = tester
        .widgetList<Text>(
          find.textContaining(' importance', skipOffstage: false),
        )
        .map((text) => text.data)
        .toList();
    expect(labels, ['High importance', 'Low importance']);
    expect(find.text('3 reports · 3 people'), findsOneWidget);
    expect(find.textContaining('Warned'), findsOneWidget);
    expect(find.text('Warn'), findsWidgets);
    expect(find.text('Ban'), findsWidgets);
    expect(find.text('Delete group'), findsWidgets);
  });

  testWidgets('admin report filters narrow the list', (tester) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    await scrollTo(tester, find.text('Members'));
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(
      find.text('Rude Member With A Very Long Display Name'),
      findsOneWidget,
    );
    expect(find.text('Free iPhones giveaway group for everyone'), findsNothing);

    await tester.tap(find.text('Low'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing matches these filters'), findsOneWidget);
  });

  testWidgets('a case opens to show each report', (tester) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    await scrollTo(tester, find.text('See the report'));
    await tester.tap(find.text('See the report'));
    await tester.pumpAndSettle();
    expect(
      find.text('Harassment or hate: insults people in the comments'),
      findsOneWidget,
    );
  });

  testWidgets('warn dialog asks for the ban length', (tester) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    await scrollTo(tester, find.text('Warn'));
    await tester.tap(find.text('Warn').first);
    await tester.pumpAndSettle();
    expect(find.text('If it continues, ban them for'), findsOneWidget);
    expect(find.text('7 days'), findsOneWidget);
    expect(find.text('Forever'), findsOneWidget);
    expect(find.text('Send warning'), findsOneWidget);
  });

  testWidgets('admin closed tab can be empty', (tester) async {
    await pumpScreen(
      tester,
      const AdminScreen(),
      staff: true,
      brightness: Brightness.dark,
    );
    await scrollTo(tester, find.text('Closed'));
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing closed yet'), findsOneWidget);
  });

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.widgetWithText(Tab, label));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, label));
    await tester.pumpAndSettle();
  }

  testWidgets('users tab lists and searches accounts', (tester) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    await openTab(tester, 'Users');
    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('Moderator'), findsOneWidget);
    expect(find.textContaining('Banned until'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ali');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Sara'), findsNothing);
  });

  testWidgets('a banned user can be unbanned, not banned again', (
    tester,
  ) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    await openTab(tester, 'Users');
    await tester.tap(find.text('Rude Member With A Very Long Display Name'));
    await tester.pumpAndSettle();
    expect(find.text('Unban'), findsOneWidget);
    expect(find.text('Ban'), findsNothing);
    expect(find.text('Warn'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('BS Data Science Semester 5'),
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );
    // Moderators cannot change roles.
    expect(find.text('Make moderator'), findsNothing);
  });

  testWidgets('super admin can make a moderator', (tester) async {
    await pumpScreen(tester, const AdminScreen(), superAdmin: true);
    await openTab(tester, 'Users');
    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();
    expect(find.text('Ban'), findsOneWidget);
    expect(find.text('Make moderator'), findsOneWidget);
  });

  testWidgets('super admin can remove a moderator, not ban them', (
    tester,
  ) async {
    await pumpScreen(tester, const AdminScreen(), superAdmin: true);
    await openTab(tester, 'Users');
    await tester.tap(find.text('Sara'));
    await tester.pumpAndSettle();
    expect(find.text('Remove moderator'), findsOneWidget);
    expect(find.text('Ban'), findsNothing);
  });

  testWidgets('groups tab shows hidden groups and can delete', (tester) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    await openTab(tester, 'Groups');
    expect(find.text('Hidden'), findsOneWidget);
    expect(find.text('3 open reports'), findsOneWidget);
    await tester.tap(find.textContaining('Free iPhones'));
    await tester.pumpAndSettle();
    expect(find.text('spam@example.com'), findsOneWidget);
    await tester.tap(find.text('Delete group'));
    await tester.pumpAndSettle();
    // The reason is required before the delete button works.
    TextButton confirm() => tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Delete group'),
    );
    expect(confirm().onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'Scam links');
    await tester.pump();
    expect(confirm().onPressed, isNotNull);
  });

  testWidgets('banned tab lists bans with an Unban button', (tester) async {
    await pumpScreen(
      tester,
      const AdminScreen(),
      staff: true,
      brightness: Brightness.dark,
    );
    await openTab(tester, 'Banned');
    expect(find.text('Banned until 30 Nov 2026'), findsOneWidget);
    expect(find.text('Banned forever'), findsOneWidget);
    expect(find.text('Unban'), findsNWidgets(2));
  });

  testWidgets('moderators do not get Announce or History', (tester) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    expect(find.widgetWithText(Tab, 'Announce'), findsNothing);
    expect(find.widgetWithText(Tab, 'History'), findsNothing);
  });

  testWidgets('super admin writes an announcement', (tester) async {
    await pumpScreen(tester, const AdminScreen(), superAdmin: true);
    await openTab(tester, 'Announce');
    expect(find.text('New: ringing alarms'), findsOneWidget);

    FilledButton send() => tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Send to everyone'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(send().onPressed, isNull);
    await tester.enterText(find.byType(TextField).at(0), 'Planned update');
    await tester.enterText(find.byType(TextField).at(1), 'Back in 5 minutes');
    await tester.pump();
    expect(send().onPressed, isNotNull);
  });

  testWidgets('super admin reads the history', (tester) async {
    await pumpScreen(tester, const AdminScreen(), superAdmin: true);
    await openTab(tester, 'History');
    expect(find.textContaining('Sara ·'), findsOneWidget);
    expect(find.textContaining('Automatic ·'), findsOneWidget);
  });
}
