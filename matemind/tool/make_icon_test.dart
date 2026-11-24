// Draws the app icon with the app's own piece art.
//
//   flutter test tool/make_icon_test.dart
//
// Writes build/icon/icon_1024.png (full square icon) and
// build/icon/foreground_1024.png + background_1024.png (Android adaptive icons).
// tool/make_icon.py then cuts them into the Android mipmap sizes.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/settings/settings.dart';
import 'package:matemind/theme/app_theme.dart';
import 'package:matemind/ui/art.dart';

const _size = 1024.0;

/// A dark knight with brass details on a brass tile (the home screen mark).
/// [part] picks the full icon, only the knight, or only the tile.
class IconArt extends StatelessWidget {
  const IconArt({super.key, this.part = 'full'});

  final String part;

  @override
  Widget build(BuildContext context) {
    // Adaptive icons crop to the middle 66 of 108 units, so the knight
    // stays inside that circle.
    final knight = part == 'full' ? _size * 0.72 : _size * 0.54;
    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (part != 'knight') ...[
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.goldSoft, AppColors.gold, AppColors.goldDeep],
                  stops: [0, 0.5, 1],
                ),
              ),
              child: SizedBox.expand(),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.4, -0.5),
                  radius: 0.8,
                  colors: [Colors.white.withValues(alpha: 0.35), Colors.white.withValues(alpha: 0)],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ],
          if (part != 'tile')
            Padding(
              padding: EdgeInsets.only(top: part == 'full' ? _size * 0.03 : 0),
              child: PieceArt(kind: PieceKind.knight, size: knight, side: Side.black, style: PieceStyle.gold),
            ),
        ],
      ),
    );
  }
}

Future<void> _render(WidgetTester tester, Widget widget, String path) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: RepaintBoundary(key: key, child: widget)),
    ),
  );
  await tester.pump();
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('app icon', (tester) async {
    tester.view.physicalSize = const Size(_size, _size);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _render(tester, const IconArt(), 'build/icon/icon_1024.png');
    await _render(tester, const IconArt(part: 'knight'), 'build/icon/foreground_1024.png');
    await _render(tester, const IconArt(part: 'tile'), 'build/icon/background_1024.png');
  });
}
