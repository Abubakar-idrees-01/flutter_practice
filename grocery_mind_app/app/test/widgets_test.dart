import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_mind/app_scope.dart';
import 'package:grocery_mind/main.dart';
import 'package:grocery_mind/screens/result_screen.dart';
import 'package:grocery_mind/services/classifier.dart';
import 'package:grocery_mind/state/app_store.dart';
import 'package:grocery_mind/theme.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

final _photo = img.encodePng(img.Image(width: 8, height: 8));

/// Phone-sized screen (360 x 800 logical pixels).
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<(AppStore, FakeClassifier)> _setup(WidgetTester tester) async {
  _phone(tester);
  SharedPreferences.setMockInitialValues({});
  return (await AppStore.open(), FakeClassifier(threshold: 0.5));
}

Widget _wrap(AppStore store, Classifier c, Widget child) => AppScope(
      store: store,
      classifier: Future.value(c),
      child: MaterialApp(theme: buildTheme(), home: child),
    );

Future<void> _openResult(WidgetTester tester, AppStore store, FakeClassifier c) async {
  final scan = await c.classify(_photo);
  final entry = store.addScan(scan.result.top.label, scan.result.top.confidence);
  await tester.pumpWidget(_wrap(store, c, ResultScreen(photo: _photo, scan: scan, entry: entry)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home shows the three tabs and the scan buttons', (tester) async {
    final (store, c) = await _setup(tester);
    await tester.pumpWidget(GroceryMindApp(store: store, classifier: Future.value(c)));
    await tester.pumpAndSettle();
    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.textContaining('knows 65 items'), findsOneWidget);
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(find.text('Shopping list'), findsOneWidget);
  });

  testWidgets('a sure result shows the name, local name and info card', (tester) async {
    final (store, c) = await _setup(tester);
    await _openResult(tester, store, c);
    expect(find.byKey(const Key('answer')), findsOneWidget);
    expect(find.text('Apple'), findsWidgets);
    expect(find.text('Seb'), findsOneWidget);
    expect(find.text('90% sure'), findsOneWidget);
    expect(find.byKey(const Key('unsure')), findsNothing);

    await tester.tap(find.text('Add to shopping list'));
    await tester.pump();
    expect(store.onList('Apple'), isTrue);
    expect(find.text('Apple added to your list.'), findsOneWidget);
  });

  testWidgets('a low score says "Not sure" and lets you pick', (tester) async {
    final (store, c) = await _setup(tester);
    c.next = {'Pear': 0.35, 'Apple': 0.3, 'Peach': 0.2};
    await _openResult(tester, store, c);
    expect(find.byKey(const Key('unsure')), findsOneWidget);
    expect(find.text('Add to shopping list'), findsNothing);

    await tester.tap(find.text('Apple').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('answer')), findsOneWidget);
    expect(find.text('Your answer'), findsOneWidget);
    expect(store.history.first.correctedTo, 'Apple');
  });

  testWidgets('history lists scans and the list tab adds typed items', (tester) async {
    final (store, c) = await _setup(tester);
    store.addScan('Banana', 0.97);
    final e = store.addScan('Pear', 0.6);
    store.correct(e, 'Apple');
    await tester.pumpWidget(GroceryMindApp(store: store, classifier: Future.value(c)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsOneWidget);
    expect(find.text('97% sure'), findsOneWidget);
    expect(find.textContaining('model said Pear'), findsOneWidget);
    expect(find.textContaining('1 corrected by you'), findsOneWidget);

    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Atta');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Atta'), findsOneWidget);
    expect(store.onList('Atta'), isTrue);
  });
}
