import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// The app's sound effects (made by `tool/make_sounds.py`).
enum Sfx {
  move,
  capture,
  castle,
  check,
  promote,
  start,
  win,
  end,
  lowTime;

  String get asset => switch (this) {
        lowTime => 'sounds/low_time.wav',
        _ => 'sounds/$name.wav',
      };
}

/// Plays short sound effects with low delay.
///
/// Nothing plays until [init] has run, so tests and previews stay silent.
abstract final class Sounds {
  static final Map<Sfx, List<AudioPlayer>> _players = {};
  static final Map<Sfx, int> _next = {};
  static bool _ready = false;

  /// Loads every sound. Call once at start-up; failures just mean silence.
  static Future<void> init() async {
    try {
      // Let the player's own music keep playing under our sounds.
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
      );
      for (final sfx in Sfx.values) {
        // Two players per sound so quick moves can overlap.
        _players[sfx] = [
          for (var i = 0; i < 2; i++)
            AudioPlayer()
              ..setPlayerMode(PlayerMode.lowLatency)
              ..setReleaseMode(ReleaseMode.stop),
        ];
        for (final p in _players[sfx]!) {
          await p.setSource(AssetSource(sfx.asset));
        }
      }
      _ready = true;
    } catch (e) {
      debugPrint('Sounds disabled: $e');
    }
  }

  static void play(Sfx sfx) {
    if (!_ready) return;
    final players = _players[sfx]!;
    final i = _next[sfx] ?? 0;
    _next[sfx] = (i + 1) % players.length;
    final p = players[i];
    p.stop().then((_) => p.resume()).catchError((Object e) {
      debugPrint('Sound failed: $e');
    });
  }
}
