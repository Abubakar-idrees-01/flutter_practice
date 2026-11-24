import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'chess_game.dart';

/// A finished game, saved so it can be reviewed later.
@immutable
class GameRecord {
  const GameRecord({
    required this.id,
    required this.playedAt,
    required this.startFen,
    required this.moves,
    required this.white,
    required this.black,
    required this.winner,
    required this.reason,
    this.you,
    this.timeControl,
  });

  final String id;
  final DateTime playedAt;
  final String startFen;

  /// Every move in engine form ("e2e4").
  final List<String> moves;

  /// Player names, e.g. "You" and "Atlas".
  final String white;
  final String black;

  /// Null for a draw.
  final Side? winner;
  final EndReason reason;

  /// The colour the phone's owner played (null in Pass & Play).
  final Side? you;
  final String? timeControl;

  String nameOf(Side side) => side == Side.white ? white : black;

  /// "1-0", "0-1" or "½-½".
  String get score => switch (winner) {
        Side.white => '1-0',
        Side.black => '0-1',
        null => '½-½',
      };

  /// From the owner's point of view: "Won", "Lost", "Draw" (or the score in
  /// Pass & Play).
  String get resultForYou {
    if (winner == null) return 'Draw';
    if (you == null) return '${winner!.label} won';
    return winner == you ? 'Won' : 'Lost';
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'at': playedAt.millisecondsSinceEpoch,
        'fen': startFen,
        'moves': moves.join(' '),
        'w': white,
        'b': black,
        'winner': winner?.name,
        'reason': reason.name,
        'you': you?.name,
        'tc': timeControl,
      };

  static GameRecord? fromJson(Map<String, Object?> j) {
    try {
      Side? side(Object? v) => v == null ? null : Side.values.byName(v as String);
      final moves = (j['moves'] as String).trim();
      return GameRecord(
        id: j['id'] as String,
        playedAt: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
        startFen: j['fen'] as String,
        moves: moves.isEmpty ? const [] : moves.split(' '),
        white: j['w'] as String,
        black: j['b'] as String,
        winner: side(j['winner']),
        reason: EndReason.values.byName(j['reason'] as String),
        you: side(j['you']),
        timeControl: j['tc'] as String?,
      );
    } catch (_) {
      return null; // a record from an older version we can't read
    }
  }
}

/// The last [limit] finished games, newest first. Saved on the phone.
class GameHistory extends ChangeNotifier {
  GameHistory({SharedPreferences? prefs, this.limit = 50}) : _prefs = prefs {
    final saved = prefs?.getStringList(_key) ?? const [];
    for (final s in saved) {
      final record = GameRecord.fromJson(jsonDecode(s) as Map<String, Object?>);
      if (record != null) _games.add(record);
    }
  }

  static const _key = 'games';
  final SharedPreferences? _prefs;
  final int limit;
  final List<GameRecord> _games = [];

  List<GameRecord> get games => List.unmodifiable(_games);

  /// Saves [record]; a record with the same id (the same game finished
  /// again after an undo) is replaced.
  void add(GameRecord record) {
    _games.removeWhere((g) => g.id == record.id);
    _games.insert(0, record);
    if (_games.length > limit) _games.removeRange(limit, _games.length);
    _prefs?.setStringList(_key, [for (final g in _games) jsonEncode(g.toJson())]);
    notifyListeners();
  }
}
