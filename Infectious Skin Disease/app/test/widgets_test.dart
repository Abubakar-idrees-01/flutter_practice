import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skinsight/app_scope.dart';
import 'package:skinsight/main.dart';
import 'package:skinsight/screens/result_screen.dart';
import 'package:skinsight/services/classifier.dart';
import 'package:skinsight/state/app_store.dart';
import 'package:skinsight/theme.dart';

import 'fakes.dart';

/// A phone-sized screen (Pixel 7: 1080 x 2400 px, 411 x 914 dp).
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

Future<(AppStore, FakeClassifier)> _setup(WidgetTester tester, {bool accepted = true}) async {
  _phone(tester);
  SharedPreferences.setMockInitialValues({if (accepted) 'disclaimer_accepted_v1': true});
  final store = await AppStore.open();
  final fake = FakeClassifier();
  await tester.pumpWidget(SkinSightApp(store: store, classifier: Future.value(fake)));
  await tester.pumpAndSettle();
  return (store, fake);
}

Future<void> _showResult(WidgetTester tester, FakeClassifier fake, AppStore store) async {
  _phone(tester);
  final scan = await fake.classify(Uint8List(0));
  final entry = store.addCheck(scan.result.top.label, scan.result.top.probability, unsure: false);
  await tester.pumpWidget(AppScope(
    store: store,
    classifier: Future<Classifier>.value(fake),
    child: MaterialApp(
      theme: buildTheme(),
      home: ResultScreen(photo: _png, scan: scan, entry: entry),
    ),
  ));
  await tester.pumpAndSettle();
}

// 1x1 PNG so Image.memory has something to draw.
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45,
  0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  testWidgets('first launch asks to accept the disclaimer', (tester) async {
    final (store, _) = await _setup(tester, accepted: false);
    expect(find.text('Welcome to SkinSight'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('start')), 200);
    await tester.tap(find.byKey(const Key('start')));
    await tester.pumpAndSettle();
    expect(store.disclaimerAccepted, isFalse,
        reason: 'Start is disabled until ticked');
    await tester.tap(find.byKey(const Key('understand')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('start')));
    await tester.pumpAndSettle();
    expect(store.disclaimerAccepted, isTrue);
    expect(find.text('Check a rash'), findsOneWidget);
  });

  testWidgets('home shows the check buttons and the three tabs', (tester) async {
    await _setup(tester);
    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);
    expect(find.text('Learn'), findsOneWidget);
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    expect(find.text('Mpox (monkeypox)'), findsOneWidget);
    await tester.tap(find.text('Measles'));
    await tester.pumpAndSettle();
    expect(find.text('Khasra (خسرہ)'), findsWidgets);
  });

  testWidgets('a confident result names it, shows all scores and the disclaimer', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.open();
    final fake = FakeClassifier();
    await _showResult(tester, fake, store);
    expect(find.byKey(const Key('answer')), findsOneWidget);
    expect(find.text('Chickenpox'), findsWidgets);
    expect(find.text('86%'), findsOneWidget);
    expect(find.text('Mpox (monkeypox)'), findsOneWidget); // in the score list
    expect(find.textContaining('This is not a diagnosis'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Get medical help now if'), 300);
    expect(find.text('Get medical help now if'), findsOneWidget);
  });

  testWidgets('a low score says Not sure and gives no disease card', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.open();
    final fake = FakeClassifier()
      ..next = {'Chickenpox': 0.4, 'Monkeypox': 0.35, 'Measles': 0.2, 'Normal': 0.05};
    await _showResult(tester, fake, store);
    expect(find.byKey(const Key('unsure')), findsOneWidget);
    expect(find.byKey(const Key('answer')), findsNothing);
    expect(find.textContaining('About chickenpox'), findsNothing);
  });

  testWidgets('the doctor answer is saved to history', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.open();
    await _showResult(tester, FakeClassifier(), store);
    await tester.scrollUntilVisible(find.byKey(const Key('doctor')), 300);
    await tester.tap(find.byKey(const Key('doctor')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Something else'));
    await tester.pumpAndSettle();
    expect(store.history.first.doctorSaid, 'Other');
  });

  testWidgets('history lists checks', (tester) async {
    final (store, _) = await _setup(tester);
    store.addCheck('Measles', 0.91, unsure: false);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Measles'), findsOneWidget);
    expect(find.textContaining('91%'), findsOneWidget);
  });
}
