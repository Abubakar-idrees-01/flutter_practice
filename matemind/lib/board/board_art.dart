import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// Square textures for the textured boards, loaded once at start.
/// Boards draw flat colours until (or unless) these are ready.
abstract final class BoardArt {
  static final Map<String, ui.Image> _images = {};

  static const _files = {
    'wood_light': 'assets/art/wood_light.jpg',
    'wood_dark': 'assets/art/wood_dark.jpg',
    'marble_light': 'assets/art/marble_light.jpg',
    'marble_dark': 'assets/art/marble_dark.jpg',
  };

  /// The light and dark texture for [name] ("wood", "marble"), if loaded.
  static (ui.Image, ui.Image)? textures(String? name) {
    if (name == null) return null;
    final light = _images['${name}_light'];
    final dark = _images['${name}_dark'];
    if (light == null || dark == null) return null;
    return (light, dark);
  }

  static Future<void> load([AssetBundle? bundle]) async {
    final assets = bundle ?? rootBundle;
    for (final MapEntry(:key, :value) in _files.entries) {
      if (_images.containsKey(key)) continue;
      try {
        final data = await assets.load(value);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        _images[key] = (await codec.getNextFrame()).image;
      } catch (_) {
        // Missing texture: the board keeps its flat colours.
      }
    }
  }
}
