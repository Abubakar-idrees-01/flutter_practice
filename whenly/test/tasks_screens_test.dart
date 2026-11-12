import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/core/utils/dates.dart';
import 'package:whenly/features/auth/presentation/forgot_password_screen.dart';
import 'package:whenly/features/auth/presentation/sign_in_screen.dart';
import 'package:whenly/features/auth/presentation/sign_up_screen.dart';
import 'package:whenly/features/groups/presentation/group_detail_screen.dart';
import 'package:whenly/features/notifications/alarm_screen.dart';
import 'package:whenly/features/notifications/alarm_service.dart';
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

    test('someone else\'s task shows done only when progress is visible', () {
      Task theirs({required bool visible}) => Task(
        id: 'x',
        groupId: 'g1',
        groupName: 'G',
        title: 'T',
        description: '',
        priority: TaskPriority.low,
        recurrence: TaskRecurrence.none,
        ringAlarm: false,
        showProgress: visible,
        canSeeProgress: visible,
        doneCount: visible ? 1 : null,
        targetCount: visible ? 1 : null,
        canAct: false,
        canEdit: false,
        canManage: false,
        assignedTo: 'u9',
      );
      expect(theirs(visible: true).isDone, isTrue);
      expect(theirs(visible: false).isDone, isFalse);
    });

    test('a draft only sends show_progress when it is set', () {
      const base = TaskDraft(
        title: 'T',
        description: '',
        priority: TaskPriority.low,
        recurrence: TaskRecurrence.none,
      );
      expect(base.toJson().containsKey('show_progress'), isFalse);
      const shared = TaskDraft(
        title: 'T',
        description: '',
        priority: TaskPriority.low,
        recurrence: TaskRecurrence.none,
        showProgress: true,
      );
      expect(shared.toJson()['show_progress'], isTrue);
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

  testWidgets('member does not see progress on a private task', (tester) async {
    await pumpScreen(
      tester,
      const TaskDetailScreen(taskId: 'p'),
      tasks: [task(id: 'p', canManage: false, canEdit: false)],
    );
    expect(find.text('Mark as done'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Progress'), findsNothing);
    expect(find.text('Ali'), findsNothing);
  });

  testWidgets('member sees progress once an admin shares it', (tester) async {
    await pumpScreen(
      tester,
      const TaskDetailScreen(taskId: 'p'),
      tasks: [
        task(id: 'p', canManage: false, canEdit: false, showProgress: true),
      ],
    );
    await scrollTo(tester, find.text('All members can see this'));
    expect(find.text('3 of 12 done'), findsOneWidget);
  });

  testWidgets('admin sees progress with a private note', (tester) async {
    await pumpScreen(
      tester,
      const TaskDetailScreen(taskId: 'p'),
      tasks: [task(id: 'p')],
    );
    await scrollTo(tester, find.text('Only the owner and admins can see this'));
  });

  testWidgets('task card hides the done count from members', (tester) async {
    await pumpScreen(
      tester,
      const TodayScreen(),
      tasks: [task(id: 'p', canManage: false)],
    );
    expect(find.text('3/12'), findsNothing);
  });

  testWidgets('task card shows the done count to admins', (tester) async {
    await pumpScreen(tester, const TodayScreen(), tasks: [task(id: 'p')]);
    expect(find.text('3/12'), findsOneWidget);
  });

  testWidgets('only managers get the share-progress switch', (tester) async {
    // g1: owner. g2: plain member.
    await pumpScreen(tester, const TaskFormScreen.create(groupId: 'g1'));
    await scrollTo(tester, find.text('Show progress to members'));
    await tester.tap(find.text('Show progress to members'));
    await tester.pumpAndSettle();
    expect(
      find.text('Everyone in the group sees who has finished.'),
      findsOneWidget,
    );

    await pumpScreen(tester, const TaskFormScreen.create(groupId: 'g2'));
    await scrollTo(tester, find.text('Create task'));
    expect(find.text('Show progress to members'), findsNothing);
  });

  test('alarm ids are stable and differ per task', () {
    final a = AlarmService.notificationId(
      '6f1c2d3e-0000-4000-8000-000000000001',
    );
    final b = AlarmService.notificationId(
      '6f1c2d3e-0000-4000-8000-000000000002',
    );
    expect(
      a,
      AlarmService.notificationId('6f1c2d3e-0000-4000-8000-000000000001'),
    );
    expect(a, isNot(b));
    // Android notification ids are signed 32-bit integers.
    expect(a, inInclusiveRange(0, 0x7fffffff));
  });

  test('a draft sends ring_alarm', () {
    const draft = TaskDraft(
      title: 'T',
      description: '',
      priority: TaskPriority.low,
      recurrence: TaskRecurrence.none,
      ringAlarm: true,
    );
    expect(draft.toJson()['ring_alarm'], isTrue);
  });

  testWidgets('alarm page offers Done and Snooze', (tester) async {
    await pumpScreen(
      tester,
      const AlarmScreen(taskId: 'a'),
      tasks: [task(id: 'a', dueAt: now.add(const Duration(hours: 1)))],
    );
    expect(find.text('Submit Database Assignment'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Snooze 10 min'), findsOneWidget);
    expect(find.text('Snooze 1 hour'), findsOneWidget);
    expect(find.text('Just stop ringing'), findsOneWidget);
  });

  testWidgets('alarm page for a finished task only closes', (tester) async {
    await pumpScreen(
      tester,
      const AlarmScreen(taskId: 'a'),
      tasks: [task(id: 'a', completedAt: now)],
      brightness: Brightness.dark,
    );
    expect(find.text('Done'), findsNothing);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('alarm switch appears once a reminder is set', (tester) async {
    await pumpScreen(tester, const TaskFormScreen.create(groupId: 'g1'));
    await scrollTo(tester, find.text('Create task'));
    expect(find.text('Ring as an alarm'), findsNothing);
  });

  testWidgets('editing a task with a reminder shows the alarm switch', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const TaskFormScreen.edit(taskId: 'a'),
      tasks: [
        task(
          id: 'a',
          dueAt: now.add(const Duration(hours: 5)),
          ringAlarm: true,
        ),
      ],
    );
    await scrollTo(tester, find.text('Ring as an alarm'));
    expect(
      find.text('Phones ring until someone taps Done or Snooze.'),
      findsOneWidget,
    );
  });

  testWidgets('task card and page mark alarm tasks', (tester) async {
    await pumpScreen(
      tester,
      const TodayScreen(),
      tasks: [
        task(
          id: 'a',
          dueAt: now.add(const Duration(hours: 5)),
          ringAlarm: true,
        ),
      ],
    );
    expect(find.text('Alarm'), findsOneWidget);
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
    await scrollTo(tester, find.text('Alarms on this phone'));
    await tester.tap(find.text('Alarms on this phone'));
    await tester.pumpAndSettle();
    expect(
      find.text('Alarm tasks show a normal notification.'),
      findsOneWidget,
    );
    await scrollTo(tester, find.text('Sign out'));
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
