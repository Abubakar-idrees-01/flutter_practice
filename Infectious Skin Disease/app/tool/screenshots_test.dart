// Renders the app's screens to PNG files with real fonts, for the docs.
//
//   flutter test tool/screenshots_test.dart
//
// Pictures land in ../docs/img/screens/ (or SHOT_DIR). The result screens use
// bundled sample pictures and the REAL model scores for them (stored in
// assets/samples/samples.json by ml/make_samples.py), so nothing is made up.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skinsight/app_scope.dart';
import 'package:skinsight/main.dart';
import 'package:skinsight/models/scan_result.dart';
import 'package:skinsight/screens/about_screen.dart';
import 'package:skinsight/screens/learn_screen.dart';
import 'package:skinsight/screens/result_screen.dart';
import 'package:skinsight/services/classifier.dart';
import 'package:skinsight/state/app_store.dart';
import 'package:skinsight/theme.dart';

import '../test/fakes.dart';

final _outDir = Platform.environment['SHOT_DIR'] ?? '../docs/img/screens';
final _rootKey = GlobalKey();

final _fonts = () {
  var dir = File(Platform.resolvedExecutable).parent;
  while (!Directory('${dir.path}/bin/cache/artifacts/material_fonts')
      .existsSync()) {
    dir = dir.parent;
  }
  return '${dir.path}/bin/cache/artifacts/material_fonts';
}();

Future<void> _loadFonts() async {
  final roboto = FontLoader('Roboto');
  for (final name in [
    'Roboto-Regular',
    'Roboto-Medium',
    'Roboto-Bold',
    'Roboto-Black',
  ]) {
    roboto.addFont(
      File('$_fonts/$name.ttf').readAsBytes().then(ByteData.sublistView),
    );
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      File('$_fonts/MaterialIcons-Regular.otf')
          .readAsBytes()
          .then(ByteData.sublistView),
    );
  await icons.load();
  final urdu = FontLoader('Noto Naskh Arabic');
  for (final w in ['Regular', 'Bold']) {
    urdu.addFont(File('/usr/share/fonts/truetype/noto/NotoNaskhArabic-$w.ttf').readAsBytes().then(ByteData.sublistView));
  }
  await urdu.load();
}

/// Uses the real model meta (threshold, test numbers) from the assets.
class _ShotClassifier extends FakeClassifier {
  _ShotClassifier() : super(threshold: _meta.threshold);
  static final _meta = ModelMeta.fromJson(
    jsonDecode(File('assets/model/model_meta.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  @override
  ModelMeta get meta => _meta;
}

List<Map<String, dynamic>> _samples() =>
    (jsonDecode(File('assets/samples/samples.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();

ScanResult _resultFor(Map<String, dynamic> s, double threshold) {
  final scores = (s['laptop_scores'] as Map<String, dynamic>).map(
    (k, v) => MapEntry(k, (v as num).toDouble()),
  );
  final labels = realLabels();
  return ScanResult.fromProbabilities(
    [for (final l in labels) scores[l] ?? 0],
    labels,
    threshold: threshold,
    millis: 85,
  );
}

double _top(Map<String, dynamic> s) =>
    (s['laptop_scores'] as Map<String, dynamic>).values
        .map((v) => (v as num).toDouble())
        .reduce((a, b) => a > b ? a : b);

String _topLabel(Map<String, dynamic> s) =>
    (s['laptop_scores'] as Map<String, dynamic>).entries
        .reduce((a, b) => (a.value as num) >= (b.value as num) ? a : b)
        .key;

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _shot(WidgetTester tester, String name) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_rootKey),
  );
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
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: home,
    ),
  ),
);

Future<AppStore> _store({bool accepted = true, bool filled = false}) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({
    if (accepted) 'disclaimer_accepted_v1': true,
  });
  final store = await AppStore.open();
  if (filled) {
    final now = DateTime.now();
    for (final (i, s)
        in _samples()
            .where(
              (s) =>
                  s['file'].toString().endsWith('_1.jpg') ||
                  s['file'].toString().endsWith('_1.png'),
            )
            .indexed) {
      final bytes = File('assets/samples/${s['file']}').readAsBytesSync();
      final e = store.addCheck(
        _topLabel(s),
        _top(s),
        unsure: _top(s) < _ShotClassifier._meta.threshold,
        thumbnail: bytes,
        time: now.subtract(Duration(hours: 5 * (4 - i))),
      );
      if (i == 1) store.setDoctorSaid(e, s['label'] as String);
    }
  }
  return store;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('welcome', (tester) async {
    await _phone(tester);
    final store = await _store(accepted: false);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _rootKey,
        child: SkinSightApp(
          store: store,
          classifier: Future.value(_ShotClassifier()),
        ),
      ),
    );
    await _shot(tester, '0_welcome');
  });

  testWidgets('home', (tester) async {
    await _phone(tester);
    final store = await _store();
    await tester.pumpWidget(
      RepaintBoundary(
        key: _rootKey,
        child: SkinSightApp(
          store: store,
          classifier: Future.value(_ShotClassifier()),
        ),
      ),
    );
    await _shot(tester, '1_home');
  });

  testWidgets('results', (tester) async {
    await _phone(tester);
    final c = _ShotClassifier();
    final samples = _samples();
    // One right, sure answer (mpox if possible) and, if any, one "Not sure".
    final sure = samples.firstWhere(
      (s) =>
          _top(s) >= c.threshold &&
          _topLabel(s) == s['label'] &&
          s['label'] == 'Monkeypox',
      orElse: () => samples.firstWhere(
        (s) => _top(s) >= c.threshold && _topLabel(s) == s['label'],
      ),
    );
    final unsure = samples.where((s) => _top(s) < c.threshold);
    for (final (name, s) in [
      ('2_result', sure),
      if (unsure.isNotEmpty) ('3_not_sure', unsure.first),
    ]) {
      final store = await _store();
      final r = _resultFor(s, c.threshold);
      final entry = store.addCheck(
        r.top.label,
        r.top.probability,
        unsure: r.verdict == Verdict.unsure,
      );
      final photo = File('assets/samples/${s['file']}').readAsBytesSync();
      await tester.pumpWidget(
        _framed(
          store,
          c,
          ResultScreen(
            key: ValueKey(name),
            photo: photo,
            scan: Scan(r, Uint8List(0)),
            entry: entry,
          ),
        ),
      );
      await _shot(tester, name);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await _shot(tester, '${name}_more');
    }
  });

  testWidgets('history', (tester) async {
    await _phone(tester);
    final store = await _store(filled: true);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _rootKey,
        child: SkinSightApp(
          store: store,
          classifier: Future.value(_ShotClassifier()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await _shot(tester, '4_history');
    await tester.tap(find.text('Learn'));
    await _shot(tester, '5_learn');
  });

  testWidgets('condition and about', (tester) async {
    await _phone(tester);
    final store = await _store();
    final c = _ShotClassifier();
    await tester.pumpWidget(
      _framed(store, c, ConditionScreen(info: c.info['Measles']!)),
    );
    await _shot(tester, '6_measles');
    await tester.pumpWidget(
      _framed(store, c, const AboutScreen(key: ValueKey('about'))),
    );
    await _shot(tester, '7_about');
  });
}
