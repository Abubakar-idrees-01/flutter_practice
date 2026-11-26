import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_mind/services/preprocess.dart';
import 'package:image/image.dart' as img;

/// Mean absolute difference (0..255) between the Dart result and Python's.
double _mad(Float32List dart, Uint8List python) {
  var sum = 0.0;
  for (var i = 0; i < dart.length; i++) {
    sum += (dart[i] - python[i]).abs();
  }
  return sum / dart.length;
}

void main() {
  test('grey letterbox bars are cut off', () {
    final im = img.Image(width: 100, height: 60);
    img.fill(im, color: img.ColorRgb8(128, 128, 128));
    img.fillRect(im, x1: 20, y1: 0, x2: 79, y2: 59, color: img.ColorRgb8(200, 30, 30));
    final t = trimGreyBars(im);
    expect(t.width, 60);
    expect(t.height, 60);
  });

  test('a picture without bars is untouched', () {
    final im = img.Image(width: 50, height: 40);
    img.fill(im, color: img.ColorRgb8(10, 200, 10));
    expect(identical(trimGreyBars(im), im), isTrue);
  });

  test('centre square keeps the middle', () {
    final sq = centerSquare(img.Image(width: 400, height: 300));
    expect((sq.width, sq.height), (300, 300));
  });

  test('output is 224 x 224 x 3 floats in 0..255', () {
    final im = img.Image(width: 640, height: 480);
    img.fill(im, color: img.ColorRgb8(255, 0, 7));
    final out = preprocessImage(im);
    expect(out.length, 224 * 224 * 3);
    expect(out.sublist(0, 3), [255, 0, 7]);
  });

  test('unreadable bytes give a friendly error', () {
    expect(() => preprocessBytes(Uint8List.fromList([1, 2, 3])), throwsFormatException);
  });

  // Same photo, prepared by Dart (app) and Python (training): must match.
  for (final name in ['square.jpg', 'portrait.jpg', 'bars.png', 'large.jpg']) {
    test('matches the training preprocessing: $name', () {
      final dart = preprocessBytes(File('test/fixtures/$name').readAsBytesSync());
      final python = File('test/fixtures/$name.rgb').readAsBytesSync();
      final mad = _mad(dart, python);
      // ignore: avoid_print
      print('$name: mean abs difference ${mad.toStringAsFixed(2)} / 255');
      expect(mad, lessThan(3.0));
    });
  }
}
