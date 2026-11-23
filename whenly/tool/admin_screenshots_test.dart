// Renders the admin and Messages screens to PNG files with sample data:
//   flutter test tool/admin_screenshots_test.dart --update-goldens \
//     --dart-define=SHOTS_DIR=/some/folder
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/core/widgets/app_background.dart';
import 'package:whenly/features/admin/presentation/admin_screen.dart';
import 'package:whenly/features/notices/data/notices_repository.dart';
import 'package:whenly/features/notices/presentation/notices_screen.dart';
import 'package:whenly/features/today/presentation/today_screen.dart';

import '../test/support.dart';
import 'screenshots_test.dart' show loadFonts, outDir;

final notices = [
  Notice(
    id: 2,
    kind: NoticeKind.warning,
    title: 'Your group "BS Data Science Semester 5" was reported',
    body:
        'People reported this for: Spam or advertising.\n\nPlease fix this '
        'and follow the Whenly rules. If it continues, your account will be '
        'banned for 7 days.',
    createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    unread: true,
  ),
  Notice(
    id: 1,
    kind: NoticeKind.announcement,
    title: 'New: ringing alarms',
    body: 'Tasks can now ring like an alarm clock until you respond.',
    createdAt: DateTime.now().subtract(const Duration(days: 3)),
    unread: false,
  ),
];

void main() {
  setUpAll(loadFonts);

  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget screen, {
    Brightness brightness = Brightness.light,
    bool tab = false,
    Future<void> Function(WidgetTester tester)? then,
  }) async {
    debugDisableShadows = false;
    await pumpScreen(
      tester,
      tab ? AppBackground(child: screen) : screen,
      brightness: brightness,
      size: const Size(390, 800),
      pixelRatio: 2,
      superAdmin: true,
      notices: notices,
    );
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    if (then != null) await then(tester);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(Uri.file('$outDir/$name.png')),
    );
    debugDisableShadows = true;
  }

  Future<void> Function(WidgetTester) openTab(String label) => (tester) async {
    await tester.ensureVisible(find.widgetWithText(Tab, label));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, label));
    await tester.pumpAndSettle();
  };

  testWidgets('reports', (t) => shot(t, 'admin_reports', const AdminScreen()));
  testWidgets(
    'reports dark',
    (t) => shot(
      t,
      'admin_reports_dark',
      const AdminScreen(),
      brightness: Brightness.dark,
      then: (tester) async {
        await tester.drag(
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
          const Offset(0, -420),
        );
      },
    ),
  );
  testWidgets(
    'warn dialog',
    (t) => shot(
      t,
      'admin_warn_dialog',
      const AdminScreen(),
      then: (tester) async {
        await tester.scrollUntilVisible(
          find.text('Warn'),
          200,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        await tester.tap(find.text('Warn').first);
      },
    ),
  );
  testWidgets(
    'users',
    (t) => shot(t, 'admin_users', const AdminScreen(), then: openTab('Users')),
  );
  testWidgets(
    'user sheet',
    (t) => shot(
      t,
      'admin_user_sheet',
      const AdminScreen(),
      then: (tester) async {
        await openTab('Users')(tester);
        await tester.tap(find.text('Ali'));
      },
    ),
  );
  testWidgets(
    'groups',
    (t) =>
        shot(t, 'admin_groups', const AdminScreen(), then: openTab('Groups')),
  );
  testWidgets(
    'banned',
    (t) => shot(
      t,
      'admin_banned_dark',
      const AdminScreen(),
      brightness: Brightness.dark,
      then: openTab('Banned'),
    ),
  );
  testWidgets(
    'announce',
    (t) => shot(
      t,
      'admin_announce',
      const AdminScreen(),
      then: openTab('Announce'),
    ),
  );
  testWidgets(
    'history',
    (t) =>
        shot(t, 'admin_history', const AdminScreen(), then: openTab('History')),
  );
  testWidgets('messages', (t) => shot(t, 'messages', const NoticesScreen()));
  testWidgets(
    'today with warning',
    (t) => shot(t, 'today_warning', const TodayScreen(), tab: true),
  );
}
