import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/main.dart';

void main() {
  Future<void> openPassAndPlay(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MateMindApp());
    await tester.tap(find.text('Pass & Play'));
    await tester.pumpAndSettle();
  }

  testWidgets('resigning shows the result and rematch starts again', (tester) async {
    await openPassAndPlay(tester);
    expect(find.text('Make the first move'), findsOneWidget);

    await tester.tap(find.text('Resign'));
    await tester.pumpAndSettle();
    expect(find.text('White resigns?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Resign'));
    await tester.pumpAndSettle();

    expect(find.text('Black wins'), findsOneWidget);
    expect(find.text('Resignation'), findsOneWidget);
    await tester.tap(find.text('Rematch'));
    await tester.pumpAndSettle();
    expect(find.text('Black wins'), findsNothing);
    expect(find.text('Make the first move'), findsOneWidget);
  });

  testWidgets('agreed draw ends the game', (tester) async {
    await openPassAndPlay(tester);
    await tester.tap(find.text('Draw'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Draw'));
    await tester.pumpAndSettle();
    expect(find.text('Draw agreed'), findsOneWidget);
  });
}
