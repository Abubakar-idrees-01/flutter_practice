// Renders Play Store screenshots (1080 x 1920) from the real screens with
// sample data:
//   flutter test tool/store_screenshots_test.dart --update-goldens \
//     --dart-define=SHOTS_DIR=/absolute/path/to/store/screenshots
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/core/widgets/app_background.dart';
import 'package:whenly/features/groups/data/group_models.dart';
import 'package:whenly/features/groups/presentation/group_detail_screen.dart';
import 'package:whenly/features/groups/presentation/my_groups_screen.dart';
import 'package:whenly/features/notifications/alarm_screen.dart';
import 'package:whenly/features/tasks/data/task_models.dart';
import 'package:whenly/features/tasks/presentation/task_detail_screen.dart';
import 'package:whenly/features/today/presentation/today_screen.dart';

import '../test/support.dart';

const outDir = String.fromEnvironment('SHOTS_DIR');

Future<void> loadFonts() async {
  final text = FontLoader('PlusJakartaSans');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    text.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$weight.ttf'));
  }
  await text.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      File(
            '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          )
          .readAsBytes()
          .then((bytes) => ByteData.view(Uint8List.fromList(bytes).buffer)),
    );
  await icons.load();
}

const _groups = [
  GroupSummary(
    id: 'g1',
    name: 'BS Data Science Semester 5',
    description: 'Class group',
    visibility: GroupVisibility.private,
    membersCanCreateTasks: false,
    myRole: GroupRole.owner,
    memberCount: 42,
    openTaskCount: 3,
  ),
  GroupSummary(
    id: 'g2',
    name: 'Family',
    description: '',
    visibility: GroupVisibility.hidden,
    membersCanCreateTasks: true,
    myRole: GroupRole.member,
    memberCount: 5,
    openTaskCount: 1,
  ),
  GroupSummary(
    id: 'g3',
    name: 'Hunza Trip 2027',
    description: '',
    visibility: GroupVisibility.public,
    membersCanCreateTasks: true,
    myRole: GroupRole.admin,
    memberCount: 9,
    openTaskCount: 0,
  ),
];

void main() {
  // Real file reads must happen outside testWidgets' fake clock.
  setUpAll(loadFonts);

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final sample = [
    task(
      id: 'db',
      title: 'Submit Database Assignment',
      dueAt: today.add(const Duration(hours: 23, minutes: 59)),
      ringAlarm: true,
      description: 'Upload the PDF to the portal before midnight.',
    ),
    task(
      id: 'fee',
      title: 'Pay the hostel fee',
      dueAt: today.add(const Duration(days: 1, hours: 12)),
      priority: TaskPriority.medium,
    ),
    task(
      id: 'bus',
      title: 'Book bus tickets for the class trip',
      dueAt: today.add(const Duration(days: 3, hours: 17)),
      priority: TaskPriority.low,
      recurrence: TaskRecurrence.weekly,
    ),
    task(
      id: 'notes',
      title: 'Share the lecture notes',
      completedAt: now,
      priority: TaskPriority.low,
    ),
  ];

  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget screen, {
    Brightness brightness = Brightness.light,
    bool tab = false,
  }) async {
    // Tab screens normally sit on the home shell's background.
    final child = tab ? AppBackground(child: screen) : screen;
    // Tests draw shadows as solid blocks unless told otherwise. This must be
    // set before the first frame, or the first paint keeps the blocks.
    debugDisableShadows = false;
    await pumpScreen(
      tester,
      child,
      tasks: sample,
      groups: _groups,
      brightness: brightness,
      size: const Size(360, 640),
      pixelRatio: 3,
    );
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(Uri.file('$outDir/$name.png')),
    );
    // Must be restored before the test ends, or the framework fails it.
    debugDisableShadows = true;
  }

  testWidgets(
    '1 today',
    (t) => shot(t, 'phone-1-today', const TodayScreen(), tab: true),
  );
  testWidgets(
    '2 groups',
    (t) => shot(t, 'phone-2-groups', const MyGroupsScreen(), tab: true),
  );
  testWidgets(
    '3 group tasks',
    (t) => shot(t, 'phone-3-group', const GroupDetailScreen(groupId: 'g1')),
  );
  testWidgets(
    '4 task',
    (t) => shot(t, 'phone-4-task', const TaskDetailScreen(taskId: 'db')),
  );
  testWidgets(
    '5 alarm',
    (t) => shot(t, 'phone-5-alarm', const AlarmScreen(taskId: 'db')),
  );
  testWidgets(
    '6 dark',
    (t) => shot(
      t,
      'phone-6-dark',
      const TodayScreen(),
      brightness: Brightness.dark,
      tab: true,
    ),
  );
}
