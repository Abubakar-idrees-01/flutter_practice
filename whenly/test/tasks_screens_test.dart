import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/core/utils/dates.dart';
import 'package:whenly/features/auth/presentation/forgot_password_screen.dart';
import 'package:whenly/features/auth/presentation/sign_in_screen.dart';
import 'package:whenly/features/auth/presentation/sign_up_screen.dart';
import 'package:whenly/features/groups/presentation/group_detail_screen.dart';
import 'package:whenly/features/profile/presentation/profile_screen.dart';
import 'package:whenly/features/tasks/data/task_models.dart';
import 'package:whenly/features/tasks/presentation/task_card.dart';
import 'package:whenly/features/tasks/presentation/task_detail_screen.dart';
import 'package:whenly/features/tasks/presentation/task_form_screen.dart';
import 'package:whenly/features/today/presentation/today_screen.dart';

import 'support.dart';

/// Scrolls the screen's list until [finder] is built and on screen. Items
/// below the fold of a ListView do not exist until they are scrolled to.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  final now = DateTime.now();
  final sample = [
    task(
      id: 'late',
      title: 'Pay hostel fee',
      dueAt: now.subtract(const Duration(hours: 3)),
    ),
    task(id: 'soon', dueAt: now.add(const Duration(hours: 5))),
    task(
      id: 'zz',
      title: 'Book the bus tickets for the whole class trip to Hunza valley',
      dueAt: now.add(const Duration(days: 2)),
      snoozedUntil: now.add(const Duration(hours: 1)),
      recurrence: TaskRecurrence.weekly,
    ),
    task(id: 'ok', title: 'Buy groceries', completedAt: now),
  ];

  group('task status', () {
    test('done wins over overdue, overdue over snoozed', () {
      expect(sample[0].status(now), TaskStatus.overdue);
      expect(sample[1].status(now), TaskStatus.todo);
      expect(sample[2].status(now), TaskStatus.snoozed);
      expect(sample[3].status(now), TaskStatus.done);
      expect(
        task(
          dueAt: now.subtract(const Duration(days: 1)),
          completedAt: now,
        ).status(now),
        TaskStatus.done,
      );
    });

    test('someone else\'s task is done when its assignee finished', () {
      final theirs = Task(
        id: 'x',
        groupId: 'g1',
        groupName: 'G',
        title: 'T',
        description: '',
        priority: TaskPriority.low,
        recurrence: TaskRecurrence.none,
        doneCount: 1,
        targetCount: 1,
        canAct: false,
        canEdit: false,
        assignedTo: 'u9',
      );
      expect(theirs.isDone, isTrue);
    });

    test('open tasks sort overdue first, snoozed last', () {
      final order = sortOpenTasks(sample.where((t) => !t.isDone), now);
      expect([for (final t in order) t.id], ['late', 'soon', 'zz']);
    });
  });

  test('formatWhen names nearby days', () {
    final base = DateTime(2026, 11, 12, 10);
    expect(
      formatWhen(DateTime(2026, 11, 12, 18), now: base),
      startsWith('Today, '),
    );
    expect(
      formatWhen(DateTime(2026, 11, 13, 9), now: base),
      startsWith('Tomorrow, '),
    );
    expect(
      formatWhen(DateTime(2026, 11, 11, 23, 59), now: base),
      startsWith('Yesterday, '),
    );
    expect(
      formatWhen(DateTime(2026, 11, 20, 9), now: base),
      startsWith('Fri 20 Nov, '),
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets('today shows counts and filters (${brightness.name})', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const TodayScreen(),
        tasks: sample,
        brightness: brightness,
      );
      expect(find.text('Hello, Abubakar'), findsOneWidget);
      expect(find.text('You have 3 tasks to do'), findsOneWidget);
      expect(find.text('Pay hostel fee'), findsOneWidget);
      expect(find.text('Buy groceries'), findsNothing);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Buy groceries'), findsOneWidget);
      expect(find.text('Pay hostel fee'), findsNothing);

      await tester.tap(find.text('Overdue'));
      await tester.pumpAndSettle();
      expect(find.text('Pay hostel fee'), findsOneWidget);
      expect(find.text('Submit Database Assignment'), findsNothing);
    });
  }

  testWidgets('today with no tasks celebrates', (tester) async {
    await pumpScreen(tester, const TodayScreen());
    expect(find.text('You have nothing to do'), findsOneWidget);
    expect(find.text('All caught up'), findsOneWidget);
  });

  testWidgets('group page lists tasks and offers Add task to managers', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const GroupDetailScreen(groupId: 'g1'),
      tasks: sample,
    );
    expect(find.text('Pay hostel fee'), findsOneWidget);
    expect(find.text('Done (1)'), findsOneWidget);
    expect(find.text('Add task'), findsOneWidget);
  });

  testWidgets('plain member has no Add task button', (tester) async {
    await pumpScreen(tester, const GroupDetailScreen(groupId: 'g2'));
    expect(find.text('Add task'), findsNothing);
    expect(find.text('No tasks yet'), findsOneWidget);
  });

  testWidgets('task page shows actions for an open task', (tester) async {
    await pumpScreen(
      tester,
      const TaskDetailScreen(taskId: 'soon'),
      tasks: sample,
    );
    expect(find.text('Mark as done'), findsOneWidget);
    expect(find.text('Snooze'), findsOneWidget);
    expect(find.byTooltip('Edit task'), findsOneWidget);
    await scrollTo(tester, find.text('3 of 12 done'));
    expect(find.text('Ali'), findsOneWidget);

    await tester.tap(find.text('Snooze'));
    await tester.pumpAndSettle();
    expect(find.text('Tomorrow morning'), findsOneWidget);
  });

  testWidgets('task page offers undo for a done task', (tester) async {
    await pumpScreen(
      tester,
      const TaskDetailScreen(taskId: 'ok'),
      tasks: sample,
      brightness: Brightness.dark,
    );
    expect(find.text('Mark as not done'), findsOneWidget);
    expect(find.text('Snooze'), findsNothing);
  });

  testWidgets('read-only task has no actions', (tester) async {
    await pumpScreen(
      tester,
      const TaskDetailScreen(taskId: 'ro'),
      tasks: [
        task(
          id: 'ro',
          canAct: false,
          canEdit: false,
          assignedTo: 'u2',
          assigneeName: 'Sara',
        ),
      ],
    );
    expect(find.text('Mark as done'), findsNothing);
    expect(find.byTooltip('Edit task'), findsNothing);
    expect(find.text('Sara'), findsOneWidget);
  });

  testWidgets('missing task explains itself', (tester) async {
    await pumpScreen(tester, const TaskDetailScreen(taskId: 'nope'));
    expect(find.text('Task not available'), findsOneWidget);
  });

  testWidgets(
    'new task form validates the title and hides repeat without a deadline',
    (tester) async {
      await pumpScreen(tester, const TaskFormScreen.create(groupId: 'g1'));
      expect(find.text('Set a deadline to repeat a task'), findsOneWidget);
      await scrollTo(tester, find.text('Create task'));
      await tester.tap(find.text('Create task'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
      await tester.pumpAndSettle();
      expect(find.text('Enter a title'), findsOneWidget);
    },
  );

  testWidgets('edit form is filled from the task', (tester) async {
    await pumpScreen(
      tester,
      const TaskFormScreen.edit(taskId: 'soon'),
      tasks: sample,
    );
    expect(find.text('Submit Database Assignment'), findsOneWidget);
    await scrollTo(tester, find.text('1 hour before'));
    await scrollTo(tester, find.text('Save changes'));
  });

  testWidgets('profile shows theme choices', (tester) async {
    await pumpScreen(tester, const ProfileScreen());
    expect(find.text('Abubakar Idrees'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('auth screens fit a small phone', (tester) async {
    await pumpScreen(tester, const SignInScreen());
    expect(find.text('Forgot password?'), findsOneWidget);
    await pumpScreen(tester, const SignUpScreen(), brightness: Brightness.dark);
    expect(find.text('Create account'), findsOneWidget);
    await pumpScreen(tester, const ForgotPasswordScreen());
    expect(find.text('Send code'), findsOneWidget);
  });
}
