import 'package:flutter/services.dart';

import '../game/chess_game.dart';
import '../settings/settings.dart';
import 'sounds.dart';

/// Sounds and vibration for things that happen in a game, following the
/// player's settings.
class GameFeedback {
  GameFeedback(this.settings);

  final AppSettings settings;

  /// A move was just played. [me] is the side the player on this phone is
  /// (null in Pass & Play, where both sides are "me").
  void moved(ChessGame game, {Side? me}) {
    final move = game.lastMove;
    if (move == null) return;
    final outcome = game.outcome;
    if (outcome != null) {
      final happy = !outcome.isDraw && (me == null || outcome.winner == me);
      _sound(happy ? Sfx.win : Sfx.end);
      _buzz(HapticFeedback.heavyImpact);
      return;
    }
    if (game.inCheck) {
      _sound(Sfx.check);
      _buzz(HapticFeedback.mediumImpact);
    } else if (move.promotion != null) {
      _sound(Sfx.promote);
      _buzz(HapticFeedback.mediumImpact);
    } else if (move.san.startsWith('O-O')) {
      _sound(Sfx.castle);
      _buzz(HapticFeedback.lightImpact);
    } else if (move.captured != null) {
      _sound(Sfx.capture);
      _buzz(HapticFeedback.mediumImpact);
    } else {
      _sound(Sfx.move);
      _buzz(HapticFeedback.lightImpact);
    }
  }

  /// The game ended without a move (resignation, agreed draw, time).
  void ended(GameOutcome outcome, {Side? me}) {
    final happy = !outcome.isDraw && (me == null || outcome.winner == me);
    _sound(happy ? Sfx.win : Sfx.end);
    _buzz(HapticFeedback.heavyImpact);
  }

  void started() => _sound(Sfx.start);

  void tookBack() {
    _sound(Sfx.move);
    _buzz(HapticFeedback.selectionClick);
  }

  void lowTime() {
    _sound(Sfx.lowTime);
    _buzz(HapticFeedback.vibrate);
  }

  void _sound(Sfx sfx) {
    if (settings.sounds) Sounds.play(sfx);
  }

  void _buzz(Future<void> Function() pattern) {
    if (settings.haptics) pattern();
  }
}
