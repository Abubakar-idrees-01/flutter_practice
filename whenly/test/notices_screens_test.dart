import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whenly/features/notices/data/notices_repository.dart';
import 'package:whenly/features/notices/presentation/notices_screen.dart';
import 'package:whenly/features/today/presentation/today_screen.dart';

import 'support.dart';

final warning = Notice(
  id: 2,
  kind: NoticeKind.warning,
  title:
      'Your group "BS Data Science Semester 5 with a long name" was reported',
  body:
      'People reported this for: Spam or advertising.\n\nPlease fix this and '
      'follow the Whenly rules. If it continues, your account will be banned '
      'for 7 days.',
  createdAt: DateTime(2026, 11, 23, 9),
  unread: true,
);

final announcement = Notice(
  id: 1,
  kind: NoticeKind.announcement,
  title: 'New: ringing alarms',
  body: 'Tasks can now ring like an alarm clock.',
  createdAt: DateTime(2026, 11, 20, 9),
  unread: false,
);

void main() {
  testWidgets('Today shows the unread count and a warning card', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const TodayScreen(),
      notices: [warning, announcement],
    );
    expect(find.byTooltip('1 new messages'), findsOneWidget);
    expect(
      find.text('Tap to read the warning from the Whenly team'),
      findsOneWidget,
    );
  });

  testWidgets('Today has no warning card once it is read', (tester) async {
    await pumpScreen(tester, const TodayScreen(), notices: [announcement]);
    expect(find.byTooltip('Messages'), findsOneWidget);
    expect(find.textContaining('Tap to read the warning'), findsNothing);
  });

  testWidgets('Messages lists warnings and announcements', (tester) async {
    await pumpScreen(
      tester,
      const NoticesScreen(),
      notices: [warning, announcement],
      brightness: Brightness.dark,
    );
    expect(find.text('Warning'), findsOneWidget);
    expect(find.text('Announcement'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.textContaining('banned for 7 days'), findsOneWidget);
  });

  testWidgets('Messages can be empty', (tester) async {
    await pumpScreen(tester, const NoticesScreen());
    expect(find.text('No messages'), findsOneWidget);
  });
}
