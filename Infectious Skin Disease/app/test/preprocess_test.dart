import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:skinsight/services/preprocess.dart';

/// Mean absolute difference (0..255) between the Dart result and Python's.
double _mad(Float32List dart, Uint8List python) {
  var sum = 0.0;
  for (var i = 0; i < dart.length; i++) {
    sum += (dart[i] - python[i]).abs();
  }
  return sum / dart.length;
}

void main() {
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

  test('a 224 px picture is not resized', () {
    final im = img.Image(width: 224, height: 224);
    expect(identical(resizeTo(im, 224), im), isTrue);
  });

  test('unreadable bytes give a friendly error', () {
    expect(() => preprocessBytes(Uint8List.fromList([1, 2, 3])), throwsFormatException);
  });

  // Same picture, prepared by Dart (app) and Python (training): must match.
  for (final name in ['ds1.jpg', 'ds2.png', 'portrait.jpg', 'large.jpg']) {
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
