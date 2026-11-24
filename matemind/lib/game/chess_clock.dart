import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'chess_game.dart';

/// How much time each player gets: [minutes] each, plus [increment]
/// seconds added after every move.
@immutable
class TimeControl {
  const TimeControl(this.minutes, [this.increment = 0]);

  final int minutes;
  final int increment;

  Duration get initial => Duration(minutes: minutes);
  Duration get bonus => Duration(seconds: increment);

  /// "5 min" or "3 | 2".
  String get label => increment == 0 ? '$minutes min' : '$minutes | $increment';

  /// Short name of the speed, e.g. "Blitz".
  String get speed {
    final estimate = minutes * 60 + increment * 40; // a 40-move game
    if (estimate < 180) return 'Bullet';
    if (estimate < 480) return 'Blitz';
    return 'Rapid';
  }

  /// The clocks offered in the app.
  static const presets = [
    TimeControl(1),
    TimeControl(3),
    TimeControl(3, 2),
    TimeControl(5),
    TimeControl(10),
    TimeControl(15, 10),
  ];

  /// "3+2" — used when saving the choice.
  String get id => '$minutes+$increment';

  static TimeControl? fromId(String? id) {
    for (final t in presets) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is TimeControl &&
      other.minutes == minutes &&
      other.increment == increment;

  @override
  int get hashCode => Object.hash(minutes, increment);
}

/// A two-sided chess clock.
///
/// Nothing runs until [start]. After each move call [switchTo] with the side
/// that must now move: the side that just moved gets its increment. When a
/// side runs out, [onFlag] is called once.
class ChessClock extends ChangeNotifier {
  ChessClock(
    this.control, {
    Duration Function()? now,
    this.onFlag,
    this.onLowTime,
  }) : _now = now ?? _systemNow(),
       _left = {Side.white: control.initial, Side.black: control.initial};

  final TimeControl control;
  final void Function(Side side)? onFlag;

  /// Called once per side when its time first drops below [lowTime].
  final void Function(Side side)? onLowTime;

  final Duration Function() _now;
  final Map<Side, Duration> _left;
  final Set<Side> _warned = {};
  Side? _running;
  Duration _since = Duration.zero;
  Timer? _ticker;
  bool _flagged = false;

  // `clock` is the real time in the app and fake time in widget tests.
  static Duration Function() _systemNow() {
    final watch = clock.stopwatch()..start();
    return () => watch.elapsed;
  }

  /// Whose clock is running, if any.
  Side? get running => _running;

  bool get isFlagged => _flagged;

  /// "Hurry up" point: a tenth of the starting time, between 5 and 20 s.
  Duration get lowTime {
    final tenth = control.initial ~/ 10;
    if (tenth < const Duration(seconds: 5)) return const Duration(seconds: 5);
    if (tenth > const Duration(seconds: 20)) return const Duration(seconds: 20);
    return tenth;
  }

  /// Time left for [side] right now.
  Duration timeLeft(Side side) {
    var left = _left[side]!;
    if (_running == side) left -= _now() - _since;
    return left.isNegative ? Duration.zero : left;
  }

  /// Starts (or moves) the clock to [side] without any increment.
  void start(Side side) {
    if (_flagged) return;
    _bank();
    _running = side;
    _since = _now();
    _ticker ??= Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => tick(),
    );
    notifyListeners();
  }

  /// The side that was running has moved: give it the increment and run
  /// the clock of [next].
  void switchTo(Side next) {
    if (_flagged) return;
    final moved = _running;
    _bank();
    if (moved != null && moved != next) {
      _left[moved] = _left[moved]! + control.bonus;
    }
    _running = next;
    _since = _now();
    _ticker ??= Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => tick(),
    );
    notifyListeners();
  }

  /// Stops both clocks (game over, or the app went to the background).
  void stop() {
    _bank();
    _running = null;
    _ticker?.cancel();
    _ticker = null;
    notifyListeners();
  }

  /// Back to the starting time with nothing running.
  void reset() {
    stop();
    _left[Side.white] = control.initial;
    _left[Side.black] = control.initial;
    _warned.clear();
    _flagged = false;
    notifyListeners();
  }

  /// Sets both clocks to what the server says (online games) and runs
  /// [running]'s clock from now, or nothing.
  void sync({required Duration white, required Duration black, Side? running}) {
    _left[Side.white] = white.isNegative ? Duration.zero : white;
    _left[Side.black] = black.isNegative ? Duration.zero : black;
    _flagged = false;
    _running = running;
    _since = _now();
    if (running == null) {
      _ticker?.cancel();
      _ticker = null;
    } else {
      _ticker ??= Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => tick(),
      );
    }
    notifyListeners();
  }

  /// Checks for low time and a fallen flag. Runs ten times a second.
  @visibleForTesting
  void tick() {
    final side = _running;
    if (side == null) return;
    final left = timeLeft(side);
    if (left < lowTime && _warned.add(side)) onLowTime?.call(side);
    if (left == Duration.zero) {
      _flagged = true;
      stop();
      onFlag?.call(side);
      return;
    }
    notifyListeners();
  }

  void _bank() {
    final side = _running;
    if (side == null) return;
    _left[side] = timeLeft(side);
    _since = _now();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

/// "4:59", or "0:08.3" in the last ten seconds.
String formatClock(Duration d) {
  final minutes = d.inMinutes;
  final seconds = d.inSeconds % 60;
  if (d < const Duration(seconds: 10)) {
    final tenths = (d.inMilliseconds % 1000) ~/ 100;
    return '0:0$seconds.$tenths';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}
