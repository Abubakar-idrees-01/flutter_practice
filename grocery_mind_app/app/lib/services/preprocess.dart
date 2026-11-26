import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Side length of the square picture the model looks at.
const int modelInputSize = 224;

/// Turns photo file bytes (JPEG/PNG) into the model's input:
/// 224 x 224 RGB pixels as floats 0..255, row by row.
///
/// Exactly the same steps as `ml/prepare_data.py`, so the phone sees photos
/// the way the model saw them in training:
///   1. decode and apply the camera's EXIF rotation,
///   2. cut flat grey (128) letterbox bars, if any,
///   3. keep the centre square,
///   4. resize to 224 x 224.
///
/// Pure Dart (no Flutter) so it can run in a background isolate and in tests.
Float32List preprocessBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Could not read this picture.');
  }
  return preprocessImage(decoded);
}

Float32List preprocessImage(img.Image source) {
  var image = img.bakeOrientation(source);
  image = trimGreyBars(image);
  image = centerSquare(image);
  image = resizeTo(image, modelInputSize);
  return toFloatRgb(image);
}

/// Removes whole rows/columns that are the flat grey (128 +/- 2) letterbox.
img.Image trimGreyBars(img.Image image) {
  bool isGrey(img.Pixel p) =>
      (p.r - 128).abs() <= 2 && (p.g - 128).abs() <= 2 && (p.b - 128).abs() <= 2;
  bool rowGrey(int y) {
    for (var x = 0; x < image.width; x++) {
      if (!isGrey(image.getPixel(x, y))) return false;
    }
    return true;
  }

  bool colGrey(int x) {
    for (var y = 0; y < image.height; y++) {
      if (!isGrey(image.getPixel(x, y))) return false;
    }
    return true;
  }

  var top = 0, bottom = image.height - 1, left = 0, right = image.width - 1;
  while (top < bottom && rowGrey(top)) {
    top++;
  }
  while (bottom > top && rowGrey(bottom)) {
    bottom--;
  }
  while (left < right && colGrey(left)) {
    left++;
  }
  while (right > left && colGrey(right)) {
    right--;
  }
  if (top == 0 && left == 0 && bottom == image.height - 1 && right == image.width - 1) {
    return image;
  }
  return img.copyCrop(image, x: left, y: top, width: right - left + 1, height: bottom - top + 1);
}

img.Image centerSquare(img.Image image) {
  final s = image.width < image.height ? image.width : image.height;
  return img.copyCrop(
    image,
    x: (image.width - s) ~/ 2,
    y: (image.height - s) ~/ 2,
    width: s,
    height: s,
  );
}

/// Picks the resize that best matches Pillow's (used in training), measured
/// in test/preprocess_test.dart: linear for small shrinks (up to 2x), area
/// averaging for big camera photos (keeps fine detail from turning to noise).
img.Image resizeTo(img.Image image, int size) {
  return img.copyResize(
    image,
    width: size,
    height: size,
    interpolation: image.width > size * 2 ? img.Interpolation.average : img.Interpolation.linear,
  );
}

Float32List toFloatRgb(img.Image image) {
  final out = Float32List(image.width * image.height * 3);
  var i = 0;
  for (final p in image) {
    out[i++] = p.r.toDouble();
    out[i++] = p.g.toDouble();
    out[i++] = p.b.toDouble();
  }
  return out;
}
