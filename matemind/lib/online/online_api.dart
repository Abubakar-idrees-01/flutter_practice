import 'package:flutter/widgets.dart';

import '../game/chess_clock.dart';
import 'online_models.dart';
import 'push_service.dart';

/// Everything the app asks the online server. The real one is
/// [SupabaseOnlineApi]; widget tests use a fake.
///
/// Methods throw [OnlineException] with a message fit to show the player.
abstract class OnlineApi {
  /// The signed-in player's id, or null.
  String? get userId;

  /// Fires when someone signs in or out.
  Stream<String?> get userChanges;

  /// Returns true if the player is signed in now, false if they must
  /// confirm their email first.
  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
  });

  Future<void> signIn({required String email, required String password});

  Future<void> signOut();

  Future<bool> usernameAvailable(String name);

  /// 'ok', 'invalid' or 'taken'.
  Future<String> setUsername(String name);

  Future<void> deleteAccount();

  /// "I have the app open" (for the online dot friends see).
  Future<void> touchPresence();

  Future<Map<String, PlayerProfile>> profiles(Iterable<String> ids);

  Stream<List<Friendship>> friendships();

  /// 'sent', 'accepted', 'pending', 'already', 'not_found', 'self' or
  /// 'too_many'.
  Future<String> addFriend(String username);

  Future<void> answerFriend(String requester, {required bool accept});

  Future<void> removeFriend(String other);

  /// The player's games, newest first, live.
  Stream<List<OnlineGame>> myGames();

  /// One game, live. Emits again on every change.
  Stream<OnlineGame?> watchGame(String id);

  Future<OnlineGame?> fetchGame(String id);

  /// [color] is the challenger's colour: 'white', 'black' or 'random'.
  /// Returns the new game's id.
  Future<String> challenge({
    required String opponent,
    required String color,
    TimeControl? control,
  });

  Future<void> answerChallenge(String id, {required bool accept});

  Future<void> cancelChallenge(String id);

  /// 'ok', 'flagged', 'stale', 'not_your_turn' or 'not_active'.
  /// Throws for an illegal move.
  Future<String> playMove(String id, String uci, int ply);

  /// Time left in ms for the side to move, 0 if the game just ended on
  /// time, -1 if no clock is running.
  Future<int> claimTimeout(String id);

  Future<void> resign(String id);

  Future<bool> abort(String id);

  Future<void> offerDraw(String id);

  Future<void> answerDraw(String id, {required bool accept});

  /// Reactions sent in a game from now on (older ones are skipped).
  Stream<GameReaction> reactions(String gameId);

  Future<bool> sendReaction(String gameId, String body);

  Future<void> registerDeviceToken(String token);

  Future<void> unregisterDeviceToken(String token);
}

/// Gives screens the [OnlineApi] (null when online play is not set up, as
/// in widget tests that don't need it) and the phone's [PushService].
class OnlineScope extends InheritedWidget {
  const OnlineScope({
    super.key,
    required this.api,
    this.push,
    required super.child,
  });

  final OnlineApi? api;
  final PushService? push;

  static OnlineScope? _scope(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OnlineScope>();

  static OnlineApi? of(BuildContext context) => _scope(context)?.api;

  static PushService? pushOf(BuildContext context) => _scope(context)?.push;

  @override
  bool updateShouldNotify(OnlineScope oldWidget) =>
      api != oldWidget.api || push != oldWidget.push;
}
