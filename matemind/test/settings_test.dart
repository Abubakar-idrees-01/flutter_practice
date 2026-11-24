import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/main.dart';
import 'package:matemind/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('settings are saved and loaded again', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await AppSettings.load();
    expect(first.boardTheme, BoardTheme.walnut);
    first
      ..boardTheme = BoardTheme.ocean
      ..pieceStyle = PieceStyle.gold
      ..sounds = false
      ..autoQueen = true;

    final again = await AppSettings.load();
    expect(again.boardTheme, BoardTheme.ocean);
    expect(again.pieceStyle, PieceStyle.gold);
    expect(again.sounds, isFalse);
    expect(again.autoQueen, isTrue);
    expect(again.haptics, isTrue); // untouched settings keep their default
  });

  test('an unknown saved theme falls back to the default', () async {
    SharedPreferences.setMockInitialValues({'boardTheme': 'neon'});
    final s = await AppSettings.load();
    expect(s.boardTheme, BoardTheme.walnut);
  });

  testWidgets('changing a theme in Settings updates the app', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = AppSettings();
    await tester.pumpWidget(MateMindApp(settings: settings));

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tournament'));
    await tester.pump();
    expect(settings.boardTheme, BoardTheme.tournament);

    await tester.tap(find.text('Show coordinates'));
    await tester.pump();
    expect(settings.showCoordinates, isFalse);
  });
}
