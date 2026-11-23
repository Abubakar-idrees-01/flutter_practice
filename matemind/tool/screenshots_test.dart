// Renders app screens to PNG files with real fonts, for checking the design
// without a phone.
//
//   flutter test tool/screenshots_test.dart
//
// Pictures land in build/screenshots/ (or SHOT_DIR if set).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/main.dart';

/// Flutter's own copy of Roboto and Material Icons, found by walking up from
/// the test runner (which lives inside the Flutter SDK).
final _fonts = () {
  var dir = File(Platform.resolvedExecutable).parent;
  while (!Directory('${dir.path}/bin/cache/artifacts/material_fonts').existsSync()) {
    dir = dir.parent;
  }
  return '${dir.path}/bin/cache/artifacts/material_fonts';
}();
final _outDir = Platform.environment['SHOT_DIR'] ?? 'build/screenshots';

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

/// Saves what is on screen as [name].png.
Future<void> shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_rootKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

final _rootKey = GlobalKey();

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(412, 915); // a typical Android phone
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RepaintBoundary(key: _rootKey, child: const MateMindApp()));
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('home', (tester) async {
    await pumpApp(tester);
    await shot(tester, 'home');
  });
}
