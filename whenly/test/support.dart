import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whenly/core/supabase/supabase_providers.dart';
import 'package:whenly/core/theme/app_theme.dart';
import 'package:whenly/core/theme/theme_mode_controller.dart';
import 'package:whenly/features/admin/data/admin_repository.dart';
import 'package:whenly/features/groups/data/group_models.dart';
import 'package:whenly/features/groups/data/group_repository.dart';
import 'package:whenly/features/notices/data/notices_repository.dart';
import 'package:whenly/features/profile/data/profile_repository.dart';
import 'package:whenly/features/tasks/data/task_models.dart';
import 'package:whenly/features/tasks/data/task_repository.dart';

const ownedGroup = GroupSummary(
  id: 'g1',
  name: 'BS Data Science Semester 5 with a very long group name',
  description: 'Class group',
  visibility: GroupVisibility.private,
  membersCanCreateTasks: false,
  myRole: GroupRole.owner,
  memberCount: 42,
  openTaskCount: 3,
);

const joinedGroup = GroupSummary(
  id: 'g2',
  name: 'Family',
  description: '',
  visibility: GroupVisibility.hidden,
  membersCanCreateTasks: false,
  myRole: GroupRole.member,
  memberCount: 1,
  openTaskCount: 0,
);

const members = [
  GroupMember(userId: 'u1', fullName: 'Ali', role: GroupRole.owner),
  GroupMember(
    userId: 'u2',
    fullName: 'Sara With A Really Long Name That Keeps Going On',
    role: GroupRole.viewer,
  ),
];

Task task({
  String id = 't1',
  String title = 'Submit Database Assignment',
  DateTime? dueAt,
  DateTime? completedAt,
  DateTime? snoozedUntil,
  String? assignedTo,
  String? assigneeName,
  bool canAct = true,
  bool canEdit = true,
  bool canManage = true,
  bool showProgress = false,
  bool ringAlarm = false,
  TaskPriority priority = TaskPriority.high,
  String description = 'Upload the PDF to the portal before midnight.',
  TaskRecurrence recurrence = TaskRecurrence.none,
}) => Task(
  id: id,
  groupId: 'g1',
  groupName: 'BS Data Science Semester 5',
  title: title,
  description: description,
  priority: priority,
  recurrence: recurrence,
  dueAt: dueAt,
  remindAt: dueAt?.subtract(const Duration(hours: 1)),
  assignedTo: assignedTo,
  assigneeName: assigneeName,
  myCompletedAt: completedAt,
  mySnoozedUntil: snoozedUntil,
  ringAlarm: ringAlarm,
  showProgress: showProgress,
  // Like the server: managers always see progress, members only when on.
  canSeeProgress: canManage || showProgress,
  doneCount: (canManage || showProgress) ? (completedAt == null ? 3 : 4) : null,
  targetCount: (canManage || showProgress) ? 12 : null,
  canAct: canAct,
  canEdit: canEdit,
  canManage: canManage,
);

/// Pumps [screen] on a small phone with fake data, so layout overflow and
/// build errors fail the test.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  List<Task> tasks = const [],
  Brightness brightness = Brightness.light,
  Size size = const Size(360, 640),
  double pixelRatio = 1,
  bool staff = false,
  List<GroupSummary> groups = const [ownedGroup, joinedGroup],
  List<Notice> notices = const [],
}) async {
  tester.view.physicalSize = size * pixelRatio;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        currentUserProvider.overrideWithValue(null),
        myProfileProvider.overrideWith(
          (ref) async => Profile(
            id: 'u1',
            fullName: 'Abubakar Idrees',
            appRole: staff ? 'moderator' : 'user',
            plan: 'free',
          ),
        ),
        myGroupsProvider.overrideWith((ref) async => groups),
        myNoticesProvider.overrideWith((ref) async => notices),
        groupMembersProvider.overrideWith((ref, id) async => members),
        groupSearchProvider.overrideWith(
          (ref, query) async => const [
            GroupSearchResult(
              id: 'g3',
              name: 'Trip to Hunza with all the university friends',
              description: 'Planning the summer trip, budget and bookings',
              visibility: GroupVisibility.public,
              memberCount: 7,
            ),
          ],
        ),
        blockedMembersProvider.overrideWith(
          (ref, id) async => const [
            BlockedMember(userId: 'u9', fullName: 'Spam Account'),
          ],
        ),
        groupActivityProvider.overrideWith(
          (ref, id) async => [
            ActivityEntry(
              kind: 'member_joined',
              summary: 'Sara joined',
              createdAt: DateTime(2026, 11, 12, 9),
            ),
          ],
        ),
        taskCommentsProvider.overrideWith(
          (ref, id) async => [
            TaskComment(
              id: 'c1',
              body: 'I uploaded mine, the portal is slow today.',
              authorId: 'u2',
              authorName: 'Sara',
              createdAt: DateTime(2026, 11, 12, 9),
            ),
          ],
        ),
        adminStatsProvider.overrideWith(
          (ref) async => const AdminStats(
            users: 120,
            newUsers: 14,
            groups: 31,
            tasks: 210,
            phones: 95,
            openReports: 1,
          ),
        ),
        reportsProvider.overrideWith(
          (ref, status) async => status != 'open'
              ? const <Report>[]
              : [
                  Report(
                    id: 'r1',
                    reason: 'Spam or advertising: keeps posting links',
                    groupName: 'Free iPhones giveaway group for everyone',
                    createdAt: DateTime(2026, 11, 13, 20),
                    memberCount: 240,
                    groupId: 'g9',
                    reporterName: 'Ali',
                  ),
                ],
        ),
        myTasksProvider.overrideWith((ref) async => tasks),
        groupTasksProvider.overrideWith((ref, id) async => tasks),
        taskProvider.overrideWith((ref, id) async {
          for (final task in tasks) {
            if (task.id == id) return task;
          }
          return null;
        }),
        taskProgressProvider.overrideWith(
          (ref, id) async => [
            TaskProgressEntry(
              userId: 'u1',
              fullName: 'Ali',
              completedAt: DateTime(2026, 11, 12, 9),
            ),
            const TaskProgressEntry(
              userId: 'u2',
              fullName: 'Sara With A Really Long Name That Keeps Going On',
            ),
          ],
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark(),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
