import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Side length of the square picture the model looks at.
const int modelInputSize = 224;

/// Turns photo file bytes (JPEG/PNG) into the model's input:
/// 224 x 224 RGB pixels as floats 0..255, row by row.
///
/// The same steps as `ml/prepare_data.py`, so the phone sees photos the way
/// the model saw them in training:
///   1. decode and apply the camera's EXIF rotation,
///   2. keep the centre square,
///   3. resize to 224 x 224.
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
  image = centerSquare(image);
  image = resizeTo(image, modelInputSize);
  return toFloatRgb(image);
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

/// Closest match to Pillow's bilinear resize used in training (measured in
/// test/preprocess_test.dart): linear for small shrinks, area averaging for
/// big camera photos (keeps fine detail from turning into noise).
img.Image resizeTo(img.Image image, int size) {
  if (image.width == size && image.height == size) return image;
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
