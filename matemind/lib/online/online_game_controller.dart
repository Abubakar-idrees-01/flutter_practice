import 'dart:async';

import 'package:flutter/foundation.dart';

import '../game/chess_clock.dart';
import '../game/chess_game.dart';
import 'online_api.dart';
import 'online_models.dart';

/// Keeps one online game on this phone in step with the server.
///
/// The server is the judge: your move shows at once, is sent to be checked,
/// and is taken back if the server refuses it. The opponent's moves, draw
/// offers and the end of the game arrive live. Clocks show the server's
/// times; when one reaches zero the server is asked to confirm it.
class OnlineGameController extends ChangeNotifier {
  OnlineGameController({required this.api, required this.gameId});

  final OnlineApi api;
  final String gameId;

  /// The latest state from the server (null while loading).
  OnlineGame? game;

  /// The position on screen: the server's moves plus your move in flight.
  ChessGame board = ChessGame();

  /// Usernames and ratings of both players once loaded.
  Map<String, PlayerProfile> players = const {};

  ChessClock? clock;

  /// Your move waiting for the server's answer.
  String? pendingUci;

  /// A message to show once (refused move, network trouble…).
  String? notice;

  /// The live connection dropped; it is being restored.
  bool reconnecting = false;

  bool notFound = false;

  StreamSubscription<OnlineGame?>? _sub;
  Timer? _retry;
  int? _clockPly;
  bool _disposed = false;

  String get me => api.userId ?? '';

  Side get mySide => game?.sideOf(me) ?? Side.white;

  String get opponentId => game?.opponentOf(me) ?? '';

  String nameOf(String id) => players[id]?.username ?? '…';

  bool get myTurn =>
      game?.status == OnlineStatus.active &&
      pendingUci == null &&
      !board.isOver &&
      board.turn == mySide;

  /// The opponent offers a draw.
  bool get drawOffered =>
      game?.status == OnlineStatus.active &&
      game?.drawOfferBy != null &&
      game!.drawOfferBy != me;

  /// You offered a draw that has not been answered.
  bool get drawOfferedByMe =>
      game?.status == OnlineStatus.active && game?.drawOfferBy == me;

  /// Before both sides have moved, the game can be called off instead.
  bool get canAbort =>
      game?.status == OnlineStatus.active && board.moves.length < 2;

  Future<void> start() async {
    _listen();
    try {
      final loaded = await api.fetchGame(gameId);
      if (loaded == null) {
        notFound = true;
        _notify();
        return;
      }
      _onGame(loaded);
      players = await api.profiles([loaded.white, loaded.black]);
      _notify();
      await _askServerClock();
    } on OnlineException catch (error) {
      notice = error.message;
      _notify();
    }
  }

  void _listen() {
    _sub?.cancel();
    _sub = api
        .watchGame(gameId)
        .listen(
          (g) {
            if (reconnecting) {
              reconnecting = false;
              _askServerClock();
            }
            if (g != null) _onGame(g);
          },
          onError: (Object error) => _connectionLost(),
          onDone: _connectionLost,
        );
  }

  void _connectionLost() {
    if (_disposed) return;
    reconnecting = true;
    _notify();
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 3), () async {
      if (_disposed) return;
      _listen();
      await refresh();
    });
  }

  /// Fetches the game again (after the app comes back to the front, or a
  /// dropped connection).
  Future<void> refresh({bool askClock = true}) async {
    try {
      final g = await api.fetchGame(gameId);
      if (g != null) {
        reconnecting = false;
        _clockPly = null;
        _onGame(g);
        if (askClock) await _askServerClock();
      }
    } on OnlineException {
      // Still offline; the live stream retries.
    }
  }

  void _onGame(OnlineGame g) {
    if (_disposed) return;
    final previous = game;
    // Live updates can overtake each other; never go back in time.
    if (previous != null &&
        g.updatedAt.isBefore(previous.updatedAt) &&
        g.ply <= previous.ply) {
      return;
    }
    game = g;
    _syncBoard(g);
    _syncClock(g);
    _notify();
  }

  void _syncBoard(OnlineGame g) {
    final local = board.uciMoves;
    final server = g.moves;
    if (_startsWith(server, local)) {
      // The opponent moved, or the server confirmed your move.
      for (final uci in server.skip(local.length)) {
        board.playUci(uci);
      }
      pendingUci = null;
    } else if (pendingUci != null &&
        local.length == server.length + 1 &&
        _startsWith(local, server)) {
      // Your move is still on its way.
    } else {
      board = ChessGame(
        fen: g.startFen == ChessGame.standardStart ? null : g.startFen,
      );
      for (final uci in server) {
        board.playUci(uci);
      }
      pendingUci = null;
    }
    if (g.outcome case final outcome? when !board.isOver) {
      board.endWith(outcome);
    }
  }

  void _syncClock(OnlineGame g) {
    final control = g.timeControl;
    if (control == null) return;
    clock ??= ChessClock(control, onFlag: _onFlag);
    if (g.status != OnlineStatus.active) {
      clock!.sync(
        white: Duration(milliseconds: g.whiteMs ?? g.baseMs!),
        black: Duration(milliseconds: g.blackMs ?? g.baseMs!),
      );
      clock!.stop();
      return;
    }
    // Only a new move restarts the clocks; a draw offer must not.
    if (_clockPly == g.ply || pendingUci != null) return;
    _clockPly = g.ply;
    clock!.sync(
      white: Duration(milliseconds: g.whiteMs ?? g.baseMs!),
      black: Duration(milliseconds: g.blackMs ?? g.baseMs!),
      running: g.ply >= 1 ? g.turn : null,
    );
  }

  /// After loading or reconnecting, the server says how much time the side
  /// to move really has left (it may have been thinking for a while).
  Future<void> _askServerClock() async {
    final g = game;
    final c = clock;
    if (g == null ||
        c == null ||
        g.status != OnlineStatus.active ||
        g.ply == 0) {
      return;
    }
    try {
      final left = await api.claimTimeout(gameId);
      if (_disposed || game?.ply != g.ply) return;
      if (left > 0) {
        final turn = g.turn;
        c.sync(
          white: turn == Side.white
              ? Duration(milliseconds: left)
              : c.timeLeft(Side.white),
          black: turn == Side.black
              ? Duration(milliseconds: left)
              : c.timeLeft(Side.black),
          running: turn,
        );
      } else if (left == 0) {
        // The game just ended on time; fetch the result (once).
        await refresh(askClock: false);
      }
    } on OnlineException {
      // Keep the estimate.
    }
  }

  /// A clock on this phone reached zero: ask the server to confirm.
  Future<void> _onFlag(Side side) async {
    try {
      final left = await api.claimTimeout(gameId);
      if (_disposed) return;
      if (left > 0) {
        // Not yet by the server's clock (delay on the line).
        final c = clock!;
        c.sync(
          white: side == Side.white
              ? Duration(milliseconds: left)
              : c.timeLeft(Side.white),
          black: side == Side.black
              ? Duration(milliseconds: left)
              : c.timeLeft(Side.black),
          running: side,
        );
      } else {
        await refresh(askClock: false);
      }
    } on OnlineException {
      _retry?.cancel();
      _retry = Timer(const Duration(seconds: 2), () => _onFlag(side));
    }
  }

  /// The board just played your move: show it and send it to the server.
  Future<void> sendMove() async {
    final g = game;
    final last = board.lastMove;
    if (g == null || last == null || pendingUci != null) return;
    final ply = board.moves.length - 1;
    if (ply != g.ply) return; // not a new move of yours
    pendingUci = last.uci;
    // Run the opponent's clock straight away, as the server will.
    final c = clock;
    if (c != null && !board.isOver) {
      if (c.running == null) {
        if (ply == 0) c.start(mySide.opponent);
      } else {
        c.switchTo(mySide.opponent);
      }
    }
    _notify();

    try {
      final result = await api.playMove(gameId, last.uci, ply);
      if (result != 'ok') {
        notice = switch (result) {
          'flagged' => 'Your time ran out.',
          'not_active' => 'The game is already over.',
          _ => 'The game moved on. Here is the latest position.',
        };
        pendingUci = null;
        await refresh();
      }
    } on OnlineException catch (error) {
      notice = error.message;
      pendingUci = null;
      await refresh();
    }
    _notify();
  }

  Future<void> resign() => _act(() => api.resign(gameId));

  Future<void> abort() => _act(() => api.abort(gameId));

  Future<void> offerDraw() => _act(() => api.offerDraw(gameId));

  Future<void> answerDraw({required bool accept}) =>
      _act(() => api.answerDraw(gameId, accept: accept));

  Future<void> answerChallenge({required bool accept}) =>
      _act(() => api.answerChallenge(gameId, accept: accept));

  Future<void> cancelChallenge() => _act(() => api.cancelChallenge(gameId));

  Future<void> _act(Future<void> Function() action) async {
    try {
      await action();
      await refresh();
    } on OnlineException catch (error) {
      notice = error.message;
      _notify();
    }
  }

  /// Takes the notice to show (once).
  String? takeNotice() {
    final text = notice;
    notice = null;
    return text;
  }

  static bool _startsWith(List<String> list, List<String> prefix) {
    if (prefix.length > list.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (list[i] != prefix[i]) return false;
    }
    return true;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _retry?.cancel();
    clock?.dispose();
    super.dispose();
  }
}
