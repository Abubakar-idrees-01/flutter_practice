import 'dart:async';

import 'package:flutter/material.dart';

import '../../board/chess_board.dart';
import '../../feedback/game_feedback.dart';
import '../../game/chess_game.dart';
import '../../game/game_history.dart';
import '../../online/online_api.dart';
import '../../online/online_game_controller.dart';
import '../../online/online_models.dart';
import '../../settings/settings.dart';
import '../../theme/app_theme.dart';
import '../../ui/art.dart';
import '../../ui/kit.dart';
import '../widgets/result_dialog.dart';
import '../review_screen.dart';
import '../widgets/move_list.dart';
import '../widgets/player_bar.dart';
import '../widgets/speech_bubble.dart';

/// One online game against a friend: the challenge while it waits for an
/// answer, then the live game, then the result.
///
/// The coach is switched off here on purpose: live advice against a person
/// would be cheating. The game is saved, so it can be reviewed afterwards.
class OnlineGameScreen extends StatefulWidget {
  const OnlineGameScreen({super.key, required this.api, required this.gameId});

  final OnlineApi api;
  final String gameId;

  @override
  State<OnlineGameScreen> createState() => _OnlineGameScreenState();
}

class _OnlineGameScreenState extends State<OnlineGameScreen> {
  late final OnlineGameController _c = OnlineGameController(
    api: widget.api,
    gameId: widget.gameId,
  );
  late final AppLifecycleListener _lifecycle;
  late GameFeedback _feedback;
  StreamSubscription<GameReaction>? _reactionSub;
  final Map<Side, String> _said = {};
  final Map<Side, Timer> _sayTimers = {};
  bool _flipped = false;

  /// Moves seen so far, for sounds (none for the moves already played when
  /// the game opens).
  int? _moveCount;
  OnlineStatus? _lastStatus;
  bool _saved = false;

  OnlineApi get _api => widget.api;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
    _c.start();
    _api.touchPresence();
    _reactionSub = _api.reactions(widget.gameId).listen((r) {
      if (r.sender != _api.userId) _say(_c.mySide.opponent, r.body);
    }, onError: (_) {});
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _c.refresh();
        _api.touchPresence();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _feedback = GameFeedback(SettingsScope.of(context));
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _c.dispose();
    _lifecycle.dispose();
    _reactionSub?.cancel();
    for (final t in _sayTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  void _onChange() {
    final g = _c.game;
    if (g == null) return;
    final count = _c.board.moves.length;
    final before = _moveCount;
    if (before != null && count > before) {
      _feedback.moved(_c.board, me: _c.mySide);
    }
    _moveCount = count;

    final status = g.status;
    final was = _lastStatus;
    _lastStatus = status;
    if (status == OnlineStatus.finished) _saveGame(g);
    if (was == OnlineStatus.active && status != OnlineStatus.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showResult();
      });
    }
    if (_c.takeNotice() case final notice?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _toast(notice);
      });
    }
    setState(() {});
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _say(Side side, String text) {
    _sayTimers[side]?.cancel();
    setState(() => _said[side] = text);
    _sayTimers[side] = Timer(const Duration(milliseconds: 3600), () {
      if (mounted && _said[side] == text) setState(() => _said.remove(side));
    });
  }

  Future<void> _react() async {
    final text = await showReactionPicker(context);
    if (text == null || !mounted) return;
    _say(_c.mySide, text);
    try {
      if (!await _api.sendReaction(widget.gameId, text) && mounted) {
        _toast('Slow down a little!');
      }
    } on OnlineException catch (error) {
      if (mounted) _toast(error.message);
    }
  }

  void _saveGame(OnlineGame g) {
    final outcome = g.outcome;
    if (_saved || outcome == null || g.moves.isEmpty) return;
    _saved = true;
    SettingsScope.of(context).history.add(
      GameRecord(
        id: 'online-${g.id}',
        playedAt: DateTime.now(),
        startFen: g.startFen,
        moves: g.moves,
        white: g.white == _api.userId ? 'You' : _c.nameOf(g.white),
        black: g.black == _api.userId ? 'You' : _c.nameOf(g.black),
        winner: outcome.winner,
        reason: outcome.reason,
        you: _c.mySide,
        timeControl: g.timeControl?.label,
      ),
    );
  }

  GameRecord? get _record {
    final g = _c.game;
    if (g == null) return null;
    for (final r in SettingsScope.of(context).history.games) {
      if (r.id == 'online-${g.id}') return r;
    }
    return null;
  }

  void _openReview() {
    final record = _record;
    if (record == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ReviewScreen(record: record)),
    );
  }

  Future<void> _rematch() async {
    final g = _c.game;
    if (g == null) return;
    try {
      final id = await _api.challenge(
        opponent: _c.opponentId,
        // Swap colours.
        color: _c.mySide == Side.white ? 'black' : 'white',
        control: g.timeControl,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OnlineGameScreen(api: _api, gameId: id),
        ),
      );
    } on OnlineException catch (error) {
      if (mounted) _toast(error.message);
    }
  }

  Future<bool> _confirm(String title, String message, String action) => confirmDialog(
    context,
    title: title,
    message: message,
    action: action,
    danger: action == 'Resign' || action == 'Leave' || action == 'Abort',
  );

  Future<void> _resignOrAbort() async {
    if (_c.canAbort) {
      if (await _confirm(
        'Call off the game?',
        'Nobody wins and ratings stay the same.',
        'Abort',
      )) {
        await _c.abort();
      }
      return;
    }
    if (await _confirm(
      'Resign?',
      '${_c.nameOf(_c.opponentId)} wins the game.',
      'Resign',
    )) {
      await _c.resign();
    }
  }

  Future<void> _offerDraw() async {
    if (await _confirm(
      'Offer a draw?',
      '${_c.nameOf(_c.opponentId)} can accept or play on.',
      'Offer draw',
    )) {
      await _c.offerDraw();
      if (mounted) _toast('Draw offered.');
    }
  }

  // ---- Result ----

  Future<void> _showResult() {
    final g = _c.game!;
    final me = _api.userId ?? '';
    final outcome = g.outcome;
    final change = g.ratingChangeFor(me);
    final rating = _c.players[me]?.rating;
    final String title;
    final ResultMood mood;
    if (g.status == OnlineStatus.aborted) {
      title = 'Game called off';
      mood = ResultMood.neutral;
    } else if (outcome == null || outcome.isDraw) {
      title = 'Draw';
      mood = ResultMood.draw;
    } else if (outcome.winner == _c.mySide) {
      title = 'You win!';
      mood = ResultMood.win;
    } else {
      title = '${_c.nameOf(_c.opponentId)} wins';
      mood = ResultMood.loss;
    }
    if (outcome != null) _feedback.ended(outcome, me: _c.mySide);

    return showDialog<void>(
      context: context,
      builder: (context) => ResultDialog(
        title: title,
        reason: outcome?.reason.label ?? 'No rating change.',
        mood: mood,
        extra: change == null
            ? null
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: (change >= 0 ? AppColors.success : AppColors.danger).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  rating == null
                      ? 'Rating ${change >= 0 ? '+' : ''}$change'
                      : 'Rating ${rating + change}  (${change >= 0 ? '+' : ''}$change)',
                  style: AppText.numbers(16, color: change >= 0 ? AppColors.success : AppColors.danger),
                ),
              ),
        onReview: _record != null && g.moves.length >= 2 ? _openReview : null,
        onRematch: _rematch,
      ),
    );
  }

  // ---- Layout ----

  @override
  Widget build(BuildContext context) {
    final g = _c.game;
    final opponent = g == null ? '' : _c.nameOf(_c.opponentId);
    final active = g?.status == OnlineStatus.active;
    return PopScope(
      canPop: !(active && g?.timeControl != null && g!.ply > 0),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirm(
          'Leave the game?',
          'Your clock keeps running. Come back any time from Play Online.',
          'Leave',
        )) {
          navigator.pop();
        }
      },
      child: Scaffold(
        body: GameBackdrop(
          glow: AppColors.online,
          child: SafeArea(
            child: Column(
              children: [
                GameHeader(
                  title: g == null ? 'Online game' : 'vs $opponent',
                  subtitle: g == null ? null : '${g.clockLabel} · online',
                  actions: [
                    GameIconButton(
                      tooltip: 'Flip board',
                      icon: Icons.swap_vert_rounded,
                      size: 40,
                      onPressed: () => setState(() => _flipped = !_flipped),
                    ),
                  ],
                ),
                Expanded(child: _body()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final g = _c.game;
    if (_c.notFound) {
      return const _Message(
        icon: Icons.search_off_rounded,
        text: 'This game is no longer available.',
      );
    }
    if (g == null) return const Center(child: CircularProgressIndicator());
    return switch (g.status) {
      OnlineStatus.invited => _invite(g),
      OnlineStatus.declined => _Message(
        icon: Icons.sentiment_dissatisfied_rounded,
        text: '${_c.nameOf(_c.opponentId)} declined the challenge.',
      ),
      OnlineStatus.cancelled => const _Message(
        icon: Icons.cancel_outlined,
        text: 'This challenge was cancelled.',
      ),
      _ => _game(g),
    };
  }

  Widget _invite(OnlineGame g) {
    final mine = g.createdBy == _api.userId;
    final opponent = _c.nameOf(_c.opponentId);
    final theirRating = _c.players[_c.opponentId]?.rating;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Opacity(
          opacity: 0.5,
          child: ChessBoard(
            game: _c.board,
            flipped: _c.mySide == Side.black,
            interactive: false,
            animate: false,
          ),
        ),
        const SizedBox(height: 22),
        Center(child: UserPortrait(name: opponent, size: 64, ring: AppColors.online)),
        const SizedBox(height: 14),
        Text(
          mine ? 'Waiting for $opponent…' : '$opponent challenges you!',
          textAlign: TextAlign.center,
          style: AppText.display(26),
        ),
        const SizedBox(height: 6),
        Text(
          '${g.clockLabel} · you play ${_c.mySide.label}'
          '${theirRating == null ? '' : ' · their rating $theirRating'}',
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(fontSize: 14.5),
        ),
        const SizedBox(height: 22),
        if (mine) ...[
          const Center(child: ThinkingDots(color: AppColors.online)),
          const SizedBox(height: 16),
          Text(
            'They got a notification. The game starts as soon as they accept.',
            textAlign: TextAlign.center,
            style: AppText.body,
          ),
          const SizedBox(height: 16),
          GameButton(
            label: 'Cancel challenge',
            style: GameButtonStyle.secondary,
            height: 48,
            onPressed: _c.cancelChallenge,
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: GameButton(
                  label: 'Decline',
                  style: GameButtonStyle.secondary,
                  onPressed: () => _c.answerChallenge(accept: false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GameButton(
                  label: 'Accept',
                  color: AppColors.online,
                  onPressed: () => _c.answerChallenge(accept: true),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _game(OnlineGame g) {
    final mySide = _c.mySide;
    final flipped = (mySide == Side.black) != _flipped;
    final top = flipped ? Side.white : Side.black;
    final over = g.status != OnlineStatus.active;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          if (_c.reconnecting)
            const _Banner(icon: Icons.wifi_off_rounded, text: 'Reconnecting…'),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _bar(top, top: true)),
          const SizedBox(height: 10),
          ChessBoard(
            game: _c.board,
            flipped: flipped,
            playableSide: mySide,
            interactive: _c.myTurn,
            onMoved: _c.sendMove,
          ),
          const SizedBox(height: 10),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _bar(top.opponent, top: false)),
          const SizedBox(height: 12),
          if (_c.drawOffered)
            _Banner(
              icon: Icons.handshake_outlined,
              text: '${_c.nameOf(_c.opponentId)} offers a draw',
              actions: [
                GameButton(
                  label: 'Decline',
                  style: GameButtonStyle.secondary,
                  height: 36,
                  expand: false,
                  onPressed: () => _c.answerDraw(accept: false),
                ),
                const SizedBox(width: 6),
                GameButton(
                  label: 'Accept',
                  height: 36,
                  expand: false,
                  onPressed: () => _c.answerDraw(accept: true),
                ),
              ],
            ),
          MoveList(moves: _c.board.moves),
          const Spacer(),
          if (g.status == OnlineStatus.active && g.ply == 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                mySide == Side.white
                    ? 'You play White: make the first move.'
                    : '${_c.nameOf(_c.opponentId)} plays White and moves first.',
                style: AppText.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          GameDock(
            children: [
              if (over) ...[
                DockButton(
                  icon: Icons.insights_rounded,
                  label: 'Review',
                  active: true,
                  onTap: _record != null && g.moves.length >= 2 ? _openReview : null,
                ),
                DockButton(icon: Icons.replay_rounded, label: 'Rematch', onTap: _rematch),
              ] else ...[
                DockButton(
                  icon: Icons.handshake_outlined,
                  label: _c.drawOfferedByMe ? 'Offered' : 'Draw',
                  onTap: _c.drawOfferedByMe || _c.canAbort ? null : _offerDraw,
                ),
                DockButton(
                  icon: _c.canAbort ? Icons.close_rounded : Icons.flag_outlined,
                  label: _c.canAbort ? 'Abort' : 'Resign',
                  onTap: _resignOrAbort,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _bar(Side side, {required bool top}) {
    final g = _c.game!;
    final id = g.playerOn(side);
    final mine = id == _api.userId;
    final rating = _c.players[id]?.rating;
    final name = mine ? 'You' : _c.nameOf(id);
    return PlayerBar(
      game: _c.board,
      side: side,
      name: name,
      subtitle: rating?.toString(),
      avatar: (ring) => UserPortrait(name: _c.nameOf(id), ring: ring),
      clock: _c.clock,
      message: _said[side],
      bubbleBelow: top,
      onReact: mine && g.status != OnlineStatus.aborted ? _react : null,
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.text,
    this.actions = const [],
  });

  final IconData icon;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.gold, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(text, style: AppText.title.copyWith(fontSize: 14)),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.textFaint),
            const SizedBox(height: 14),
            Text(text, textAlign: TextAlign.center, style: AppText.display(20)),
          ],
        ),
      ),
    );
  }
}
