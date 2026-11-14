// Renders the main screens to PNG files with sample data, for design review:
//   flutter test tool/screenshots_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/features/auth/presentation/sign_in_screen.dart';
import 'package:whenly/features/groups/presentation/create_group_screen.dart';
import 'package:whenly/features/groups/presentation/group_detail_screen.dart';
import 'package:whenly/features/groups/presentation/my_groups_screen.dart';
import 'package:whenly/features/profile/presentation/profile_screen.dart';
import 'package:whenly/features/tasks/data/task_models.dart';
import 'package:whenly/features/tasks/presentation/task_detail_screen.dart';
import 'package:whenly/features/tasks/presentation/task_form_screen.dart';
import 'package:whenly/features/today/presentation/today_screen.dart';
import 'package:whenly/core/widgets/app_background.dart';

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

void main() {
  // Real file reads must happen outside testWidgets' fake clock.
  setUpAll(loadFonts);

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
      title: 'Book bus tickets for the class trip',
      dueAt: now.add(const Duration(days: 2)),
      snoozedUntil: now.add(const Duration(hours: 1)),
      recurrence: TaskRecurrence.weekly,
    ),
    task(id: 'ok', title: 'Buy groceries', completedAt: now),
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
      brightness: brightness,
      size: const Size(390, 800),
      pixelRatio: 2,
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
    'today light',
    (t) => shot(t, 'today_light', const TodayScreen(), tab: true),
  );
  testWidgets(
    'today dark',
    (t) => shot(
      t,
      'today_dark',
      const TodayScreen(),
      brightness: Brightness.dark,
      tab: true,
    ),
  );
  testWidgets(
    'groups',
    (t) => shot(t, 'groups_light', const MyGroupsScreen(), tab: true),
  );
  testWidgets(
    'group detail',
    (t) =>
        shot(t, 'group_detail_light', const GroupDetailScreen(groupId: 'g1')),
  );
  testWidgets(
    'task detail',
    (t) => shot(t, 'task_detail_light', const TaskDetailScreen(taskId: 'soon')),
  );
  testWidgets(
    'task detail dark',
    (t) => shot(
      t,
      'task_detail_dark',
      const TaskDetailScreen(taskId: 'late'),
      brightness: Brightness.dark,
    ),
  );
  testWidgets(
    'task form',
    (t) =>
        shot(t, 'task_form_light', const TaskFormScreen.create(groupId: 'g1')),
  );
  testWidgets(
    'create group dark',
    (t) => shot(
      t,
      'create_group_dark',
      const CreateGroupScreen(),
      brightness: Brightness.dark,
    ),
  );
  testWidgets('sign in', (t) => shot(t, 'sign_in_light', const SignInScreen()));
  testWidgets(
    'profile dark',
    (t) => shot(
      t,
      'profile_dark',
      const ProfileScreen(),
      brightness: Brightness.dark,
      tab: true,
    ),
  );
}
