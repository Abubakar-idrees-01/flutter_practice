// Renders the app's screens to PNG files with real fonts, for the docs.
//
//   flutter test tool/screenshots_test.dart
//
// Pictures land in ../docs/img/screens/ (or SHOT_DIR). The result screens use
// the bundled sample photos and the REAL model answers for them (stored in
// assets/samples/samples.json by ml/make_samples.py), so nothing is made up.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_mind/app_scope.dart';
import 'package:grocery_mind/main.dart';
import 'package:grocery_mind/models/scan_result.dart';
import 'package:grocery_mind/screens/about_screen.dart';
import 'package:grocery_mind/screens/result_screen.dart';
import 'package:grocery_mind/services/classifier.dart';
import 'package:grocery_mind/state/app_store.dart';
import 'package:grocery_mind/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fakes.dart';

final _outDir = Platform.environment['SHOT_DIR'] ?? '../docs/img/screens';
final _rootKey = GlobalKey();

final _fonts = () {
  var dir = File(Platform.resolvedExecutable).parent;
  while (!Directory('${dir.path}/bin/cache/artifacts/material_fonts').existsSync()) {
    dir = dir.parent;
  }
  return '${dir.path}/bin/cache/artifacts/material_fonts';
}();

Future<void> _loadFonts() async {
  final roboto = FontLoader('Roboto');
  for (final name in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold', 'Roboto-Black']) {
    roboto.addFont(File('$_fonts/$name.ttf').readAsBytes().then(ByteData.sublistView));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(File('$_fonts/MaterialIcons-Regular.otf').readAsBytes().then(ByteData.sublistView));
  await icons.load();
}

/// Uses the real model meta (threshold, test numbers) from the assets.
class _ShotClassifier extends FakeClassifier {
  _ShotClassifier() : super(threshold: _meta.threshold);
  static final _meta = ModelMeta.fromJson(
      jsonDecode(File('assets/model/model_meta.json').readAsStringSync()) as Map<String, dynamic>);
  @override
  ModelMeta get meta => _meta;
}

List<Map<String, dynamic>> _samples() =>
    (jsonDecode(File('assets/samples/samples.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();

Scan _scanFor(Map<String, dynamic> s, double threshold) {
  final top3 = (s['model_top3'] as List).cast<List>();
  return Scan(
    ScanResult(
      guesses: [for (final g in top3) Guess(g[0] as String, (g[1] as num).toDouble())],
      threshold: threshold,
      millis: 96,
    ),
    Uint8List(0),
  );
}

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _shot(WidgetTester tester, String name) async {
  // Let real image decoding finish, then draw a few frames.
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_rootKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Widget _framed(AppStore store, Classifier c, Widget home) => RepaintBoundary(
      key: _rootKey,
      child: AppScope(
        store: store,
        classifier: Future.value(c),
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home),
      ),
    );

Future<AppStore> _store({bool filled = false}) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  final store = await AppStore.open();
  if (filled) {
    final now = DateTime.now();
    for (final (i, s) in _samples().take(6).indexed) {
      final top = (s['model_top3'] as List).first as List;
      final bytes = File('assets/samples/${s['file']}').readAsBytesSync();
      store.addScan(top[0] as String, (top[1] as num).toDouble(),
          thumbnail: bytes, time: now.subtract(Duration(minutes: 7 * (6 - i))));
    }
    store.correct(store.history[2], store.history[2].label == 'Apple' ? 'Pear' : 'Apple');
    for (final item in ['Milk', 'Banana', 'Atta', 'Tomato']) {
      store.addToList(item);
    }
    store.toggle(store.shoppingList.last);
  }
  return store;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('home', (tester) async {
    await _phone(tester);
    final store = await _store();
    await tester.pumpWidget(RepaintBoundary(
        key: _rootKey, child: GroceryMindApp(store: store, classifier: Future.value(_ShotClassifier()))));
    await _shot(tester, '1_home');
  });

  testWidgets('results', (tester) async {
    await _phone(tester);
    final c = _ShotClassifier();
    final samples = _samples();
    // One sure answer and (if any) one "Not sure".
    final sure = samples.firstWhere((s) => ((s['model_top3'] as List).first as List)[1] as num >= c.threshold);
    final unsure = samples.where((s) => ((s['model_top3'] as List).first as List)[1] as num < c.threshold);
    for (final (name, s) in [('2_result', sure), if (unsure.isNotEmpty) ('3_not_sure', unsure.first)]) {
      final store = await _store();
      final scan = _scanFor(s, c.threshold);
      final entry = store.addScan(scan.result.top.label, scan.result.top.confidence);
      final photo = File('assets/samples/${s['file']}').readAsBytesSync();
      await tester.pumpWidget(_framed(store, c, ResultScreen(photo: photo, scan: scan, entry: entry)));
      await _shot(tester, name);
      if (name == '2_result') {
        await tester.drag(find.byType(ListView), const Offset(0, -520));
        await _shot(tester, '2b_result_info');
      }
    }
  });

  testWidgets('history and list', (tester) async {
    await _phone(tester);
    final store = await _store(filled: true);
    await tester.pumpWidget(RepaintBoundary(
        key: _rootKey, child: GroceryMindApp(store: store, classifier: Future.value(_ShotClassifier()))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await _shot(tester, '4_history');
    await tester.tap(find.text('List'));
    await _shot(tester, '5_list');
  });

  testWidgets('about', (tester) async {
    await _phone(tester);
    final store = await _store();
    await tester.pumpWidget(_framed(store, _ShotClassifier(), const AboutScreen()));
    await _shot(tester, '6_about');
  });

}
