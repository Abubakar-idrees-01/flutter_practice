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
    scrollable: find.byType(Scrollable).first,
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

  testWidgets('admin screen lists reports with actions', (tester) async {
    await pumpScreen(tester, const AdminScreen(), staff: true);
    expect(find.text('120'), findsOneWidget);
    await scrollTo(tester, find.text('Ban account'));
    expect(find.text('Dismiss'), findsOneWidget);
    expect(find.text('Delete group'), findsOneWidget);
  });

  testWidgets('admin closed tab can be empty', (tester) async {
    await pumpScreen(
      tester,
      const AdminScreen(),
      staff: true,
      brightness: Brightness.dark,
    );
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing closed yet'), findsOneWidget);
  });
}
