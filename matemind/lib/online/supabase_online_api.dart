import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../game/chess_clock.dart';
import 'online_api.dart';
import 'online_models.dart';

/// MateMind's Supabase project. The publishable key is meant to be in the
/// app: what players may do is decided by the database's own rules.
const supabaseUrl = 'https://yezwrgqoiohavcvxgtaw.supabase.co';
const supabasePublishableKey = 'sb_publishable_BN8ZFVdlFdkHcOn2q2BUVA_NwjJs6ae';

/// The real server: Supabase auth, database functions, Realtime and the
/// `game` edge function that checks moves.
class SupabaseOnlineApi implements OnlineApi {
  SupabaseOnlineApi(this._client);

  final SupabaseClient _client;

  @override
  String? get userId => _client.auth.currentUser?.id;

  @override
  Stream<String?> get userChanges =>
      _client.auth.onAuthStateChange.map((s) => s.session?.user.id).distinct();

  @override
  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
  }) => _guard(() async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'username': username.trim()},
    );
    return response.session != null;
  });

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(
        () => _client.auth.signInWithPassword(
          email: email.trim(),
          password: password,
        ),
      );

  @override
  Future<void> signOut() => _guard(() => _client.auth.signOut());

  @override
  Future<bool> usernameAvailable(String name) => _guard(
    () async =>
        await _client.rpc('username_available', params: {'p_name': name.trim()})
            as bool,
  );

  @override
  Future<String> setUsername(String name) => _guard(
    () async =>
        await _client.rpc('set_username', params: {'p_name': name.trim()})
            as String,
  );

  @override
  Future<void> deleteAccount() => _guard(() async {
    await _client.rpc('delete_my_account');
    await _client.auth.signOut();
  });

  @override
  Future<void> touchPresence() async {
    try {
      await _client.rpc('touch_presence');
    } catch (error) {
      debugPrint('touch_presence failed: $error');
    }
  }

  @override
  Future<Map<String, PlayerProfile>> profiles(
    Iterable<String> ids,
  ) => _guard(() async {
    final wanted = ids.toSet().toList();
    if (wanted.isEmpty) return const {};
    final rows = await _client.from('profiles').select().inFilter('id', wanted);
    return {
      for (final row in rows) row['id'] as String: PlayerProfile.fromJson(row),
    };
  });

  @override
  Stream<List<Friendship>> friendships() => _client
      .from('friendships')
      .stream(primaryKey: ['requester', 'addressee'])
      .map((rows) => [for (final r in rows) Friendship.fromJson(r)]);

  @override
  Future<String> addFriend(String username) => _guard(
    () async =>
        await _client.rpc('add_friend', params: {'p_username': username.trim()})
            as String,
  );

  @override
  Future<void> answerFriend(String requester, {required bool accept}) => _guard(
    () => _client.rpc(
      'answer_friend',
      params: {'p_requester': requester, 'p_accept': accept},
    ),
  );

  @override
  Future<void> removeFriend(String other) =>
      _guard(() => _client.rpc('remove_friend', params: {'p_other': other}));

  @override
  Stream<List<OnlineGame>> myGames() => _client
      .from('games')
      .stream(primaryKey: ['id'])
      .order('updated_at')
      .limit(60)
      .map((rows) => [for (final r in rows) OnlineGame.fromJson(r)]);

  @override
  Stream<OnlineGame?> watchGame(String id) => _client
      .from('games')
      .stream(primaryKey: ['id'])
      .eq('id', id)
      .map((rows) => rows.isEmpty ? null : OnlineGame.fromJson(rows.first));

  @override
  Future<OnlineGame?> fetchGame(String id) => _guard(() async {
    final row = await _client.from('games').select().eq('id', id).maybeSingle();
    return row == null ? null : OnlineGame.fromJson(row);
  });

  @override
  Future<String> challenge({
    required String opponent,
    required String color,
    TimeControl? control,
  }) => _guard(
    () async => await _client.rpc(
      'challenge',
      params: {
        'p_opponent': opponent,
        'p_color': color,
        'p_base_ms': control?.initial.inMilliseconds,
        'p_increment_ms': control?.bonus.inMilliseconds ?? 0,
      },
    ) as String,
  );

  @override
  Future<void> answerChallenge(String id, {required bool accept}) => _guard(
    () => _client.rpc(
      'answer_challenge',
      params: {'p_game': id, 'p_accept': accept},
    ),
  );

  @override
  Future<void> cancelChallenge(String id) =>
      _guard(() => _client.rpc('cancel_challenge', params: {'p_game': id}));

  @override
  Future<String> playMove(String id, String uci, int ply) => _guard(() async {
    try {
      final response = await _client.functions.invoke(
        'game',
        body: {'game_id': id, 'uci': uci, 'ply': ply},
      );
      return (response.data as Map)['result'] as String;
    } on FunctionException catch (error) {
      if (error.status == 422) {
        throw const OnlineException('That move is not allowed.');
      }
      rethrow;
    }
  });

  @override
  Future<int> claimTimeout(String id) => _guard(
    () async =>
        await _client.rpc('claim_timeout', params: {'p_game': id}) as int,
  );

  @override
  Future<void> resign(String id) =>
      _guard(() => _client.rpc('resign', params: {'p_game': id}));

  @override
  Future<bool> abort(String id) => _guard(
    () async => await _client.rpc('abort_game', params: {'p_game': id}) as bool,
  );

  @override
  Future<void> offerDraw(String id) =>
      _guard(() => _client.rpc('offer_draw', params: {'p_game': id}));

  @override
  Future<void> answerDraw(String id, {required bool accept}) => _guard(
    () =>
        _client.rpc('answer_draw', params: {'p_game': id, 'p_accept': accept}),
  );

  @override
  Stream<GameReaction> reactions(String gameId) {
    final seen = <int>{};
    var first = true;
    return _client
        .from('game_reactions')
        .stream(primaryKey: ['id'])
        .eq('game_id', gameId)
        .expand((rows) {
          final fresh = <GameReaction>[];
          for (final row in rows) {
            final reaction = GameReaction.fromJson(row);
            if (seen.add(reaction.id) && !first) fresh.add(reaction);
          }
          first = false;
          return fresh;
        });
  }

  @override
  Future<bool> sendReaction(String gameId, String body) => _guard(
    () async => await _client.rpc(
      'send_reaction',
      params: {'p_game': gameId, 'p_body': body},
    ) as bool,
  );

  @override
  Future<void> registerDeviceToken(String token) => _guard(
    () => _client.rpc(
      'register_device_token',
      params: {'p_token': token, 'p_platform': 'android'},
    ),
  );

  @override
  Future<void> unregisterDeviceToken(String token) => _guard(
    () => _client.rpc('unregister_device_token', params: {'p_token': token}),
  );

  /// Turns server and network errors into short, friendly messages.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on OnlineException {
      rethrow;
    } on AuthException catch (error) {
      throw OnlineException(_authMessage(error));
    } on PostgrestException catch (error) {
      debugPrint('Server error: ${error.message}');
      final message = error.message;
      if (message.contains('only challenge friends')) {
        throw const OnlineException('You can only challenge friends.');
      }
      if (message.contains('too many open challenges')) {
        throw const OnlineException(
          'You have too many open challenges. Cancel some first.',
        );
      }
      if (message.contains('no longer open')) {
        throw const OnlineException('This challenge is no longer open.');
      }
      throw const OnlineException('Something went wrong. Please try again.');
    } on SocketException {
      throw const OnlineException('No internet connection.');
    } on TimeoutException {
      throw const OnlineException('The server took too long. Try again.');
    } catch (error) {
      debugPrint('Online error: $error');
      if ('$error'.contains('SocketException') ||
          '$error'.contains('ClientException') ||
          '$error'.contains('Failed host lookup')) {
        throw const OnlineException('No internet connection.');
      }
      throw const OnlineException('Something went wrong. Please try again.');
    }
  }

  static String _authMessage(AuthException error) {
    final code = error.code ?? '';
    final text = error.message.toLowerCase();
    if (code == 'invalid_credentials' || text.contains('invalid login')) {
      return 'Wrong email or password.';
    }
    if (code == 'user_already_exists' || text.contains('already registered')) {
      return 'That email already has an account. Sign in instead.';
    }
    if (code == 'email_not_confirmed') {
      return 'Please confirm your email first (check your inbox).';
    }
    if (code == 'weak_password' || text.contains('password should')) {
      return 'Please choose a longer password (at least 6 characters).';
    }
    if (code == 'email_address_invalid' || text.contains('invalid format')) {
      return 'That email address does not look right.';
    }
    if (code == 'over_email_send_rate_limit' || code.contains('rate_limit')) {
      return 'Too many tries. Please wait a minute and try again.';
    }
    if (error is AuthRetryableFetchException) {
      return 'No internet connection.';
    }
    return error.message;
  }
}
