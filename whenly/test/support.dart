import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whenly/core/supabase/supabase_providers.dart';
import 'package:whenly/core/theme/app_theme.dart';
import 'package:whenly/core/theme/theme_mode_controller.dart';
import 'package:whenly/features/admin/data/admin_repository.dart';
import 'package:whenly/features/admin/data/report_category.dart';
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

final adminUsers = [
  AdminUser(
    id: 'u9',
    fullName: 'Rude Member With A Very Long Display Name',
    email: 'rude.member.with.a.long.address@example.com',
    appRole: 'user',
    plan: 'free',
    createdAt: DateTime(2026, 11, 1),
    lastSignInAt: DateTime(2026, 11, 22),
    isBanned: true,
    bannedUntil: DateTime(2026, 11, 30),
    banReason: 'Harassment or hate',
    groupCount: 2,
    reportCount: 3,
  ),
  AdminUser(
    id: 'u3',
    fullName: 'Sara',
    email: 'sara@example.com',
    appRole: 'moderator',
    plan: 'free',
    createdAt: DateTime(2026, 11, 2),
    isBanned: false,
    groupCount: 1,
    reportCount: 0,
  ),
  AdminUser(
    id: 'u4',
    fullName: 'Ali',
    email: 'ali@example.com',
    appRole: 'user',
    plan: 'pro',
    createdAt: DateTime(2026, 11, 3),
    isBanned: false,
    groupCount: 4,
    reportCount: 0,
  ),
];

final openCases = [
  ReportCase(
    reportId: 'r2',
    groupId: 'g1',
    groupName: 'BS Data Science Semester 5',
    memberCount: 42,
    reportedUserId: 'u9',
    reportedUserName: 'Rude Member With A Very Long Display Name',
    reportCount: 1,
    reporterCount: 1,
    categories: const [ReportCategory.harassment],
    priority: ReportPriority.high,
    firstAt: DateTime(2026, 11, 22, 18),
    lastAt: DateTime(2026, 11, 22, 18),
    reports: [
      CaseReport(
        id: 'r2',
        reason: 'Harassment or hate: insults people in the comments',
        category: ReportCategory.harassment,
        createdAt: DateTime(2026, 11, 22, 18),
        reporterName: 'Sara',
      ),
    ],
  ),
  ReportCase(
    reportId: 'r1',
    groupId: 'g9',
    groupName: 'Free iPhones giveaway group for everyone',
    memberCount: 240,
    ownerName: 'Spam Account',
    reportCount: 3,
    reporterCount: 3,
    categories: const [ReportCategory.spam, ReportCategory.other],
    priority: ReportPriority.low,
    firstAt: DateTime(2026, 11, 13, 20),
    lastAt: DateTime(2026, 11, 21, 9),
    warnedAt: DateTime(2026, 11, 21, 9),
    reports: [
      CaseReport(
        id: 'r1',
        reason: 'Spam or advertising: keeps posting links',
        category: ReportCategory.spam,
        createdAt: DateTime(2026, 11, 13, 20),
        reporterName: 'Ali',
      ),
    ],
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
  bool superAdmin = false,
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
            appRole: superAdmin
                ? 'super_admin'
                : (staff ? 'moderator' : 'user'),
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
            openReports: 4,
            banned: 2,
          ),
        ),
        adminUsersProvider.overrideWith(
          (ref, query) async => [
            for (final user in adminUsers)
              if (query.isEmpty ||
                  user.fullName.toLowerCase().contains(query.toLowerCase()))
                user,
          ],
        ),
        adminUserGroupsProvider.overrideWith(
          (ref, id) async => const [
            AdminUserGroup(
              groupId: 'g1',
              name: 'BS Data Science Semester 5',
              visibility: GroupVisibility.private,
              role: GroupRole.owner,
              memberCount: 42,
            ),
          ],
        ),
        adminGroupsProvider.overrideWith(
          (ref, query) async => [
            AdminGroup(
              id: 'g9',
              name: 'Free iPhones giveaway group for everyone who joins today',
              description: 'Click the link in the first task',
              visibility: GroupVisibility.hidden,
              ownerId: 'u9',
              ownerName: 'Spam Account',
              memberCount: 240,
              taskCount: 12,
              openReportCount: 3,
              createdAt: DateTime(2026, 11, 10),
            ),
          ],
        ),
        adminGroupMembersProvider.overrideWith(
          (ref, id) async => [
            AdminGroupMember(
              userId: 'u9',
              fullName: 'Spam Account',
              email: 'spam@example.com',
              role: GroupRole.owner,
              joinedAt: DateTime(2026, 11, 10),
            ),
          ],
        ),
        bannedAccountsProvider.overrideWith(
          (ref) async => [
            BannedAccount(
              userId: 'u9',
              fullName: 'Rude Member With A Very Long Display Name',
              email: 'rude.member.with.a.long.address@example.com',
              reason: 'Harassment or hate (insulted people in comments)',
              bannedUntil: DateTime(2026, 11, 30),
              bannedByName: 'Abubakar',
              createdAt: DateTime(2026, 11, 23),
            ),
            BannedAccount(
              userId: 'u8',
              fullName: 'Scammer',
              email: 'scam@example.com',
              reason: 'Scam or fraud',
              createdAt: DateTime(2026, 11, 20),
            ),
          ],
        ),
        announcementsProvider.overrideWith(
          (ref) async => [
            Announcement(
              id: 1,
              title: 'New: ringing alarms',
              body: 'Tasks can now ring like an alarm clock.',
              createdAt: DateTime(2026, 11, 20, 9),
              sentByName: 'Abubakar',
            ),
          ],
        ),
        adminLogProvider.overrideWith(
          (ref) async => [
            AdminLogEntry(
              id: 2,
              action: 'ban',
              summary:
                  'Account banned for 7 days: Rude Member (reported in '
                  '"BS Data Science Semester 5")',
              actorName: 'Sara',
              createdAt: DateTime(2026, 11, 23, 10),
            ),
            AdminLogEntry(
              id: 1,
              action: 'warn',
              summary:
                  'Automatic warning to Spam Account (owner of "Free iPhones")',
              createdAt: DateTime(2026, 11, 21, 9),
            ),
          ],
        ),
        reportCasesProvider.overrideWith(
          (ref, open) async => open ? openCases : const <ReportCase>[],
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
