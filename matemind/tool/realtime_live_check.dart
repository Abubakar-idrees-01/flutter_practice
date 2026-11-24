// Live check that Realtime delivers game changes and reactions to the other
// player, the way the app listens for them. Uses two throwaway test accounts
// that are already friends (see tool/online_live_test.py):
//
//   MM_A_EMAIL=... MM_B_EMAIL=... MM_PASSWORD=... dart run tool/realtime_live_check.dart
import 'dart:async';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:supabase/supabase.dart';

const url = 'https://yezwrgqoiohavcvxgtaw.supabase.co';
const key = 'sb_publishable_BN8ZFVdlFdkHcOn2q2BUVA_NwjJs6ae';

Future<SupabaseClient> signIn(String email, String password) async {
  final client = SupabaseClient(url, key);
  await client.auth.signInWithPassword(email: email, password: password);
  return client;
}

Future<void> main() async {
  final env = Platform.environment;
  final a = await signIn(env['MM_A_EMAIL']!, env['MM_PASSWORD']!);
  final b = await signIn(env['MM_B_EMAIL']!, env['MM_PASSWORD']!);
  final bId = b.auth.currentUser!.id;
  var failed = false;
  void check(String name, bool ok) {
    stdout.writeln('${ok ? '  ok  ' : '  FAIL'} $name');
    if (!ok) failed = true;
  }

  // Each live stream keeps its latest value; checks wait until it matches.
  List<Map<String, dynamic>> lobby = const [];
  Map<String, dynamic>? game;
  List<Map<String, dynamic>> reactions = const [];
  Future<void> waitFor(bool Function() ok, String what) async {
    for (var i = 0; i < 100 && !ok(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (!ok()) throw TimeoutException('No live update: $what');
  }

  final lobbySub = a
      .from('games')
      .stream(primaryKey: ['id'])
      .order('updated_at')
      .limit(60)
      .listen((rows) => lobby = rows);
  await Future<void>.delayed(const Duration(seconds: 3));

  final gameId = await a.rpc(
    'challenge',
    params: {
      'p_opponent': bId,
      'p_color': 'white',
      'p_base_ms': 300000,
      'p_increment_ms': 0,
    },
  ) as String;
  await waitFor(
    () => lobby.any((r) => r['id'] == gameId),
    'new challenge in the lobby',
  );
  check('a new challenge appears in the lobby live', true);

  // A opens the game; B accepts and moves; A sees both live.
  final gameSub = a
      .from('games')
      .stream(primaryKey: ['id'])
      .eq('id', gameId)
      .listen((rows) {
        if (rows.isNotEmpty) game = rows.first;
      });
  final reactSub = a
      .from('game_reactions')
      .stream(primaryKey: ['id'])
      .eq('game_id', gameId)
      .listen((rows) => reactions = rows);
  await waitFor(() => game != null, 'first game load');
  await Future<void>.delayed(const Duration(seconds: 2));

  await b.rpc('answer_challenge', params: {'p_game': gameId, 'p_accept': true});
  await waitFor(() => game!['status'] == 'active', 'accept');
  check('the accept arrives live', game!['white_ms'] == 300000);

  await a.functions.invoke(
    'game',
    body: {'game_id': gameId, 'uci': 'e2e4', 'ply': 0},
  );
  final answer = await b.functions.invoke(
    'game',
    body: {'game_id': gameId, 'uci': 'c7c5', 'ply': 1},
  );
  check('B\'s move is accepted', (answer.data as Map)['result'] == 'ok');
  await waitFor(() => (game!['moves'] as List).length == 2, 'opponent move');
  check(
    'the opponent\'s move arrives live',
    (game!['moves'] as List).last == 'c7c5',
  );
  check('the clock is running', game!['turn_started_at'] != null);

  await b.rpc('send_reaction', params: {'p_game': gameId, 'p_body': '🔥'});
  await waitFor(() => reactions.any((r) => r['body'] == '🔥'), 'reaction');
  check('a reaction arrives live', true);

  // A third person sees nothing: the game list is private.
  final stranger = SupabaseClient(url, key);
  final peek = await stranger.from('games').select().eq('id', gameId);
  check('logged-out visitors cannot read the game', peek.isEmpty);

  await b.rpc('resign', params: {'p_game': gameId});
  await waitFor(() => game!['status'] == 'finished', 'result');
  check('the result arrives live', game!['reason'] == 'resignation');

  await lobbySub.cancel();
  await gameSub.cancel();
  await reactSub.cancel();
  await a.dispose();
  await b.dispose();
  await stranger.dispose();
  stdout.writeln(
    failed ? 'Some checks failed.' : 'All realtime checks passed.',
  );
  exit(failed ? 1 : 0);
}
