import 'dart:async';

import 'package:matemind/game/chess_clock.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/online/online_api.dart';
import 'package:matemind/online/online_models.dart';

/// An in-memory stand-in for the online server, following the same rules
/// as the real database for the parts the screens use. Tests drive the
/// opponent with [opponentMoves], [opponentReacts] and [updateGame].
class FakeOnlineApi implements OnlineApi {
  FakeOnlineApi({String? signedInAs}) : _userId = signedInAs;

  String? _userId;
  final _users = StreamController<String?>.broadcast();
  final _changed = StreamController<void>.broadcast();
  final _reactions = StreamController<GameReaction>.broadcast();

  final Map<String, PlayerProfile> players = {};
  final Map<String, (String id, String password)> _accounts = {};
  final List<Friendship> friends = [];
  final Map<String, OnlineGame> games = {};
  final List<String> calls = [];

  /// What playMove answers next instead of checking the move (e.g. 'stale').
  String? nextMoveAnswer;

  /// What claimTimeout answers (0 ends the game on time, like the server).
  int timeoutAnswer = -1;

  int _ids = 0;
  int _ticks = 0;

  DateTime _now() =>
      DateTime(2026, 11, 24).add(Duration(milliseconds: ++_ticks));

  void addPlayer(String id, String username, {int rating = 1200}) {
    players[id] = PlayerProfile(
      id: id,
      username: username,
      rating: rating,
      lastSeenAt: DateTime.now(),
    );
  }

  /// A game waiting for an answer, or already [active].
  String addGame({
    required String white,
    required String black,
    String? createdBy,
    OnlineStatus status = OnlineStatus.active,
    TimeControl? control,
  }) {
    final id = 'game${++_ids}';
    final base = control?.initial.inMilliseconds;
    games[id] = OnlineGame(
      id: id,
      white: white,
      black: black,
      createdBy: createdBy ?? white,
      status: status,
      baseMs: base,
      incrementMs: control?.bonus.inMilliseconds ?? 0,
      whiteMs: base,
      blackMs: base,
      updatedAt: _now(),
    );
    _changed.add(null);
    return id;
  }

  void updateGame(String id, OnlineGame Function(OnlineGame g) change) {
    games[id] = change(games[id]!).copyWith(updatedAt: _now());
    _changed.add(null);
  }

  void opponentMoves(String gameId, String uci) {
    final g = games[gameId]!;
    final player = g.playerOn(g.turn);
    final saved = _userId;
    _userId = player;
    _apply(g, uci);
    _userId = saved;
  }

  void opponentReacts(String gameId, String body) {
    final g = games[gameId]!;
    _reactions.add(
      GameReaction(
        id: ++_ids,
        gameId: gameId,
        sender: g.opponentOf(_userId!),
        body: body,
      ),
    );
  }

  void finish(String id, String result, EndReason reason, {int change = 8}) {
    updateGame(
      id,
      (g) => g.copyWith(
        status: OnlineStatus.finished,
        result: result,
        reason: reason.name,
        whiteRatingChange: result == '1-0' ? change : -change,
        blackRatingChange: result == '1-0' ? -change : change,
      ),
    );
  }

  String _apply(OnlineGame g, String uci) {
    final board = ChessGame(
      fen: g.startFen == ChessGame.standardStart ? null : g.startFen,
    );
    for (final m in g.moves) {
      board.playUci(m);
    }
    if (!board.playUci(uci)) {
      throw const OnlineException('That move is not allowed.');
    }
    final outcome = board.outcome;
    updateGame(
      g.id,
      (old) => old.copyWith(
        moves: [...old.moves, uci],
        fen: board.fen,
        status: outcome == null ? null : OnlineStatus.finished,
        result: outcome == null
            ? null
            : outcome.winner == null
            ? '1/2-1/2'
            : outcome.winner == Side.white
            ? '1-0'
            : '0-1',
        reason: outcome?.reason.name,
        drawOfferBy: old.drawOfferBy == _userId ? old.drawOfferBy : null,
      ),
    );
    return 'ok';
  }

  // ---- OnlineApi ----

  @override
  String? get userId => _userId;

  @override
  Stream<String?> get userChanges => _users.stream;

  @override
  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    calls.add('signUp');
    if (_accounts.containsKey(email)) {
      throw const OnlineException(
        'That email already has an account. Sign in instead.',
      );
    }
    final id = 'user${++_ids}';
    _accounts[email] = (id, password);
    addPlayer(id, username);
    _userId = id;
    _users.add(id);
    return true;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    final account = _accounts[email];
    if (account == null || account.$2 != password) {
      throw const OnlineException('Wrong email or password.');
    }
    _userId = account.$1;
    _users.add(_userId);
  }

  @override
  Future<void> signOut() async {
    _userId = null;
    _users.add(null);
  }

  @override
  Future<bool> usernameAvailable(String name) async => !players.values.any(
    (p) => p.username.toLowerCase() == name.toLowerCase(),
  );

  @override
  Future<String> setUsername(String name) async => 'ok';

  @override
  Future<void> deleteAccount() async => signOut();

  @override
  Future<void> touchPresence() async {}

  @override
  Future<Map<String, PlayerProfile>> profiles(Iterable<String> ids) async => {
    for (final id in ids) id: ?players[id],
  };

  Stream<T> _live<T>(T Function() read) => Stream.multi((controller) {
    controller.add(read());
    final sub = _changed.stream.listen((_) => controller.add(read()));
    controller.onCancel = sub.cancel;
  });

  @override
  Stream<List<Friendship>> friendships() => _live(
    () => [
      for (final f in friends)
        if (f.requester == _userId || f.addressee == _userId) f,
    ],
  );

  @override
  Future<String> addFriend(String username) async {
    calls.add('addFriend $username');
    final other = players.values.where(
      (p) => p.username.toLowerCase() == username.trim().toLowerCase(),
    );
    if (other.isEmpty) return 'not_found';
    if (other.first.id == _userId) return 'self';
    friends.add(
      Friendship(
        requester: _userId!,
        addressee: other.first.id,
        accepted: false,
      ),
    );
    _changed.add(null);
    return 'sent';
  }

  @override
  Future<void> answerFriend(String requester, {required bool accept}) async {
    final i = friends.indexWhere(
      (f) => f.requester == requester && f.addressee == _userId,
    );
    if (i < 0) return;
    if (accept) {
      friends[i] = Friendship(
        requester: requester,
        addressee: _userId!,
        accepted: true,
      );
    } else {
      friends.removeAt(i);
    }
    _changed.add(null);
  }

  @override
  Future<void> removeFriend(String other) async {
    friends.removeWhere(
      (f) => {f.requester, f.addressee}.containsAll({other, _userId}),
    );
    _changed.add(null);
  }

  @override
  Stream<List<OnlineGame>> myGames() => _live(
    () => [
      for (final g in games.values)
        if (g.isPlayer(_userId ?? '')) g,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)),
  );

  @override
  Stream<OnlineGame?> watchGame(String id) => _live(() => games[id]);

  @override
  Future<OnlineGame?> fetchGame(String id) async => games[id];

  @override
  Future<String> challenge({
    required String opponent,
    required String color,
    TimeControl? control,
  }) async {
    calls.add('challenge $opponent $color ${control?.id}');
    final white = color != 'black';
    return addGame(
      white: white ? _userId! : opponent,
      black: white ? opponent : _userId!,
      createdBy: _userId,
      status: OnlineStatus.invited,
      control: control,
    );
  }

  @override
  Future<void> answerChallenge(String id, {required bool accept}) async {
    calls.add('answerChallenge $accept');
    updateGame(
      id,
      (g) => g.copyWith(
        status: accept ? OnlineStatus.active : OnlineStatus.declined,
      ),
    );
  }

  @override
  Future<void> cancelChallenge(String id) async =>
      updateGame(id, (g) => g.copyWith(status: OnlineStatus.cancelled));

  @override
  Future<String> playMove(String id, String uci, int ply) async {
    calls.add('move $uci $ply');
    final answer = nextMoveAnswer;
    if (answer != null) {
      nextMoveAnswer = null;
      return answer;
    }
    final g = games[id]!;
    if (g.status != OnlineStatus.active) return 'not_active';
    if (g.ply != ply) return 'stale';
    if (g.playerOn(g.turn) != _userId) return 'not_your_turn';
    return _apply(g, uci);
  }

  @override
  Future<int> claimTimeout(String id) async {
    calls.add('claimTimeout');
    final g = games[id]!;
    if (timeoutAnswer == 0 && g.status == OnlineStatus.active) {
      // Like the server: the side to move loses on time.
      finish(id, g.turn == Side.white ? '0-1' : '1-0', EndReason.timeout);
    }
    return timeoutAnswer;
  }

  @override
  Future<void> resign(String id) async {
    calls.add('resign');
    final g = games[id]!;
    finish(id, g.white == _userId ? '0-1' : '1-0', EndReason.resignation);
  }

  @override
  Future<bool> abort(String id) async {
    calls.add('abort');
    updateGame(id, (g) => g.copyWith(status: OnlineStatus.aborted));
    return true;
  }

  @override
  Future<void> offerDraw(String id) async {
    calls.add('offerDraw');
    updateGame(id, (g) => g.copyWith(drawOfferBy: _userId));
  }

  @override
  Future<void> answerDraw(String id, {required bool accept}) async {
    calls.add('answerDraw $accept');
    if (accept) {
      updateGame(
        id,
        (g) => g.copyWith(
          status: OnlineStatus.finished,
          result: '1/2-1/2',
          reason: EndReason.agreement.name,
          whiteRatingChange: 0,
          blackRatingChange: 0,
          drawOfferBy: null,
        ),
      );
    } else {
      updateGame(id, (g) => g.copyWith(drawOfferBy: null));
    }
  }

  @override
  Stream<GameReaction> reactions(String gameId) =>
      _reactions.stream.where((r) => r.gameId == gameId);

  @override
  Future<bool> sendReaction(String gameId, String body) async {
    calls.add('react $body');
    return true;
  }

  @override
  Future<void> registerDeviceToken(String token) async {}

  @override
  Future<void> unregisterDeviceToken(String token) async {}
}
