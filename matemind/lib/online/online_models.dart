import 'package:flutter/foundation.dart';

import '../game/chess_clock.dart';
import '../game/chess_game.dart';

/// A player's public profile.
@immutable
class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.username,
    this.rating = 1200,
    this.games = 0,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.lastSeenAt,
  });

  factory PlayerProfile.fromJson(Map<String, dynamic> json) => PlayerProfile(
    id: json['id'] as String,
    username: json['username'] as String,
    rating: json['rating'] as int? ?? 1200,
    games: json['games'] as int? ?? 0,
    wins: json['wins'] as int? ?? 0,
    losses: json['losses'] as int? ?? 0,
    draws: json['draws'] as int? ?? 0,
    lastSeenAt: _date(json['last_seen_at']),
  );

  final String id;
  final String username;
  final int rating;
  final int games;
  final int wins;
  final int losses;
  final int draws;
  final DateTime? lastSeenAt;

  /// Had the app open in the last two minutes.
  bool get isOnline =>
      lastSeenAt != null &&
      DateTime.now().difference(lastSeenAt!) < const Duration(minutes: 2);
}

/// A friend request or friendship between two players.
@immutable
class Friendship {
  const Friendship({
    required this.requester,
    required this.addressee,
    required this.accepted,
  });

  factory Friendship.fromJson(Map<String, dynamic> json) => Friendship(
    requester: json['requester'] as String,
    addressee: json['addressee'] as String,
    accepted: json['status'] == 'accepted',
  );

  final String requester;
  final String addressee;
  final bool accepted;

  String otherThan(String me) => requester == me ? addressee : requester;
}

enum OnlineStatus { invited, active, finished, declined, cancelled, aborted }

/// One online game as the server stores it.
@immutable
class OnlineGame {
  const OnlineGame({
    required this.id,
    required this.white,
    required this.black,
    required this.createdBy,
    required this.status,
    this.baseMs,
    this.incrementMs = 0,
    this.startFen = ChessGame.standardStart,
    this.fen = ChessGame.standardStart,
    this.moves = const [],
    this.whiteMs,
    this.blackMs,
    this.drawOfferBy,
    this.result,
    this.reason,
    this.whiteRatingChange,
    this.blackRatingChange,
    required this.updatedAt,
  });

  factory OnlineGame.fromJson(Map<String, dynamic> json) => OnlineGame(
    id: json['id'] as String,
    white: json['white'] as String,
    black: json['black'] as String,
    createdBy: json['created_by'] as String,
    status: OnlineStatus.values.byName(json['status'] as String),
    baseMs: json['base_ms'] as int?,
    incrementMs: json['increment_ms'] as int? ?? 0,
    startFen: json['start_fen'] as String? ?? ChessGame.standardStart,
    fen: json['fen'] as String? ?? ChessGame.standardStart,
    moves: [for (final m in json['moves'] as List? ?? const []) m as String],
    whiteMs: json['white_ms'] as int?,
    blackMs: json['black_ms'] as int?,
    drawOfferBy: json['draw_offer_by'] as String?,
    result: json['result'] as String?,
    reason: json['reason'] as String?,
    whiteRatingChange: json['white_rating_change'] as int?,
    blackRatingChange: json['black_rating_change'] as int?,
    updatedAt: _date(json['updated_at']) ?? DateTime.now(),
  );

  final String id;
  final String white;
  final String black;
  final String createdBy;
  final OnlineStatus status;

  /// Starting time per player in ms; null means no clock.
  final int? baseMs;
  final int incrementMs;
  final String startFen;
  final String fen;

  /// Every move so far, e.g. "e2e4", "e7e8q".
  final List<String> moves;

  /// Time left at the start of the current turn.
  final int? whiteMs;
  final int? blackMs;
  final String? drawOfferBy;

  /// "1-0", "0-1" or "1/2-1/2" once finished.
  final String? result;

  /// An [EndReason] name once finished.
  final String? reason;
  final int? whiteRatingChange;
  final int? blackRatingChange;
  final DateTime updatedAt;

  OnlineGame copyWith({
    OnlineStatus? status,
    String? fen,
    List<String>? moves,
    int? whiteMs,
    int? blackMs,
    Object? drawOfferBy = _keep,
    String? result,
    String? reason,
    int? whiteRatingChange,
    int? blackRatingChange,
    DateTime? updatedAt,
  }) => OnlineGame(
    id: id,
    white: white,
    black: black,
    createdBy: createdBy,
    status: status ?? this.status,
    baseMs: baseMs,
    incrementMs: incrementMs,
    startFen: startFen,
    fen: fen ?? this.fen,
    moves: moves ?? this.moves,
    whiteMs: whiteMs ?? this.whiteMs,
    blackMs: blackMs ?? this.blackMs,
    drawOfferBy: identical(drawOfferBy, _keep)
        ? this.drawOfferBy
        : drawOfferBy as String?,
    result: result ?? this.result,
    reason: reason ?? this.reason,
    whiteRatingChange: whiteRatingChange ?? this.whiteRatingChange,
    blackRatingChange: blackRatingChange ?? this.blackRatingChange,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  static const Object _keep = Object();

  int get ply => moves.length;

  bool isPlayer(String userId) => userId == white || userId == black;

  Side sideOf(String userId) => userId == white ? Side.white : Side.black;

  String opponentOf(String userId) => userId == white ? black : white;

  String playerOn(Side side) => side == Side.white ? white : black;

  Side get turn => fen.split(' ')[1] == 'w' ? Side.white : Side.black;

  bool get isOpen =>
      status == OnlineStatus.invited || status == OnlineStatus.active;

  TimeControl? get timeControl => baseMs == null
      ? null
      : TimeControl(baseMs! ~/ 60000, incrementMs ~/ 1000);

  /// "5 min", "3 | 2" or "No clock".
  String get clockLabel => timeControl?.label ?? 'No clock';

  int? ratingChangeFor(String userId) =>
      userId == white ? whiteRatingChange : blackRatingChange;

  /// How the game ended, once it is finished.
  GameOutcome? get outcome {
    if (status != OnlineStatus.finished) return null;
    final why = EndReason.values.asNameMap()[reason] ?? EndReason.resignation;
    return switch (result) {
      '1-0' => GameOutcome(why, Side.white),
      '0-1' => GameOutcome(why, Side.black),
      _ => GameOutcome(why),
    };
  }
}

/// An emoji or quick phrase sent during an online game.
@immutable
class GameReaction {
  const GameReaction({
    required this.id,
    required this.gameId,
    required this.sender,
    required this.body,
  });

  factory GameReaction.fromJson(Map<String, dynamic> json) => GameReaction(
    id: json['id'] as int,
    gameId: json['game_id'] as String,
    sender: json['sender'] as String,
    body: json['body'] as String,
  );

  final int id;
  final String gameId;
  final String sender;
  final String body;
}

/// Something went wrong talking to the server; [message] is shown as is.
class OnlineException implements Exception {
  const OnlineException(this.message);

  final String message;

  @override
  String toString() => message;
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;
