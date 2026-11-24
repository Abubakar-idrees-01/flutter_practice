import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../board/chess_board.dart';
import '../coach/coach.dart';
import '../engine/engine.dart';
import '../feedback/game_feedback.dart';
import '../game/bot_talk.dart';
import '../game/bots.dart';
import '../game/chess_clock.dart';
import '../game/chess_game.dart';
import '../game/game_history.dart';
import '../openings/openings.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'review_screen.dart';
import 'settings_screen.dart';
import 'widgets/coach_bubble.dart';
import 'widgets/move_list.dart';
import 'widgets/player_bar.dart';
import 'widgets/result_dialog.dart';
import 'widgets/speech_bubble.dart';
import '../ui/kit.dart';

/// A game on this phone: Pass & Play (no [bot]) or against a computer bot.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    this.bot,
    this.humanSide = Side.white,
    this.timeControl,
  });

  /// The computer opponent, or null for two players sharing the phone.
  final Bot? bot;

  /// Which colour the person plays against the bot.
  final Side humanSide;

  /// Chess clock for the game, or null to play without one.
  final TimeControl? timeControl;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final _game = ChessGame();
  final _random = Random();
  late bool _flipped = widget.bot != null && widget.humanSide == Side.black;
  bool _resultShown = false;
  late GameFeedback _feedback;
  int _moveCount = 0;

  late final ChessClock? _clock = widget.timeControl == null
      ? null
      : ChessClock(widget.timeControl!, onFlag: _onFlag, onLowTime: _onLowTime);
  late final AppLifecycleListener _lifecycle;
  late AppSettings _settings;

  // Speech bubbles: what each side said, cleared after a few seconds.
  final Map<Side, String> _said = {};
  final Map<Side, Timer> _sayTimers = {};

  // The bot's mood: its score after its last move, and what it already said.
  String _gameId = DateTime.now().millisecondsSinceEpoch.toString();
  int? _botPrevScore;
  Timer? _laterTimer;
  final Set<BotMoment> _botSaidOnce = {};
  String? _botLastWords; // shown in the result dialog

  // Coach state: the comment on the move at [_coachPly].
  CoachNote? _coachNote;
  int? _coachPly;
  int _coachToken = 0;

  // Bot state. [_generation] changes on undo / new game so a reply that was
  // still being calculated for an old position is thrown away.
  bool _thinking = false;
  int _generation = 0;
  EngineReply? _lastBotReply;

  // Hint state.
  (String, String)? _hint;
  bool _hintLoading = false;

  Bot? get _bot => widget.bot;
  bool get _vsBot => _bot != null;
  Side get _botSide => widget.humanSide.opponent;

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
    // An offline game should not lose time while the phone is put away.
    _lifecycle = AppLifecycleListener(
      onHide: _pauseClock,
      onShow: _resumeClock,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _feedback.started();
      _maybeBotMove();
      _botSaysLater(BotMoment.greet, const Duration(milliseconds: 600));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settings = SettingsScope.of(context);
    _feedback = GameFeedback(_settings);
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _game.dispose();
    _lifecycle.dispose();
    _clock?.dispose();
    for (final t in _sayTimers.values) {
      t.cancel();
    }
    _laterTimer?.cancel();
    super.dispose();
  }

  void _onGameChanged() {
    _hint = null;
    final outcome = _game.outcome;
    final previousCount = _moveCount;
    _playFeedback(outcome);
    _syncClock(previousCount);
    _maybeCoach(previousCount);
    if (outcome == null) {
      _resultShown = false; // an undo can bring a finished game back
    } else if (!_resultShown) {
      _resultShown = true;
      _botFinalWords(outcome);
      _saveGame(outcome);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showResult(outcome);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeBotMove());
  }

  void _playFeedback(GameOutcome? outcome) {
    final count = _game.moves.length;
    final me = _vsBot ? widget.humanSide : null;
    if (count > _moveCount) {
      _feedback.moved(_game, me: me);
    } else if (count == 0 && _moveCount > 0) {
      _feedback.started(); // new game or rematch
    } else if (count < _moveCount) {
      _feedback.tookBack();
    } else if (outcome != null && !_resultShown) {
      _feedback.ended(outcome, me: me); // resignation, draw or time
    }
    _moveCount = count;
  }

  /// Asks the coach about the move just played (your moves against a bot,
  /// every move in Pass & Play). An undo removes comments on lost moves.
  void _maybeCoach(int previousCount) {
    final count = _game.moves.length;
    if (count <= previousCount) {
      if (_coachPly != null && _coachPly! >= count) {
        _coachToken++;
        _coachNote = null;
        _coachPly = null;
      }
      return;
    }
    if (!_settings.coachTips) return;
    final ply = count - 1;
    final move = _game.moves[ply];
    if (_vsBot && move.side != widget.humanSide) return;

    final token = ++_coachToken;
    _coachPly = ply;
    _coachNote = null;
    coachMoveInBackground(
      CoachRequest(
        startFen: _game.startFen,
        movesBefore: _game.uciMoves.sublist(0, ply),
        played: move.uci,
      ),
    ).then((note) {
      if (!mounted || token != _coachToken) return;
      final moves = _game.moves;
      if (moves.length <= ply || moves[ply].uci != move.uci) return;
      setState(() => _coachNote = note);
    });
  }

  /// Goes back to just before the move the coach commented on, optionally
  /// drawing the better move as an arrow.
  void _retryCoachedMove({required bool showBest}) {
    final ply = _coachPly;
    final note = _coachNote;
    if (ply == null || note == null) return;
    _cancelThinking();
    while (_game.moves.length > ply && _game.canUndo) {
      _game.undo();
    }
    final best = note.best;
    setState(() {
      if (showBest && best != null) {
        _hint = (best.substring(0, 2), best.substring(2, 4));
      }
    });
  }

  void _toggleCoach() {
    _settings.coachTips = !_settings.coachTips;
    if (!_settings.coachTips) {
      _coachToken++;
      _coachNote = null;
      _coachPly = null;
    }
    _toast(_settings.coachTips ? 'Coach tips on' : 'Coach tips off');
    setState(() {});
  }

  /// Keeps the clock in step with the game: it starts after White's first
  /// move, switches after every move, and stops when the game ends.
  void _syncClock(int previousCount) {
    final clock = _clock;
    if (clock == null) return;
    if (_game.isOver || _game.moves.isEmpty) {
      clock.stop();
    } else if (_game.moves.length > previousCount) {
      clock.switchTo(_game.turn);
    } else {
      clock.start(_game.turn); // after an undo: no increment
    }
  }

  void _pauseClock() => _clock?.stop();

  void _resumeClock() {
    final clock = _clock;
    if (clock == null ||
        _game.isOver ||
        _game.moves.isEmpty ||
        clock.isFlagged) {
      return;
    }
    clock.start(_game.turn);
  }

  void _onFlag(Side side) {
    _cancelThinking();
    _game.flag(side);
  }

  void _onLowTime(Side side) {
    if (!_vsBot || side == widget.humanSide) _feedback.lowTime();
  }

  Future<void> _openSettings() async {
    _pauseClock();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    if (mounted) _resumeClock();
  }

  Future<void> _maybeBotMove() async {
    final bot = _bot;
    if (!mounted ||
        bot == null ||
        _thinking ||
        _game.isOver ||
        _game.turn != _botSide) {
      return;
    }
    final generation = ++_generation;
    setState(() => _thinking = true);

    final watch = Stopwatch()..start();
    final book =
        _game.startFen == ChessGame.standardStart &&
            _game.moves.length < bot.bookPlies
        ? OpeningBook.pick(_game.uciMoves, _random)
        : null;
    final reply = book != null
        ? EngineReply(move: book, score: 0, depth: 0)
        : await thinkInBackground(
            EngineRequest(
              startFen: _game.startFen,
              moves: _game.uciMoves,
              strength: _clock == null
                  ? bot.strength
                  : bot.strength.withTimeLimit(_botTimeBudgetMs(_clock)),
              seed: _random.nextInt(1 << 30),
            ),
          );
    // A short pause feels like a person thinking, even for instant bots,
    // but not when its clock is nearly out.
    final hurry =
        _clock != null &&
        _clock.timeLeft(_botSide) < const Duration(seconds: 30);
    final pause =
        (hurry ? 0 : 500 + _random.nextInt(400)) - watch.elapsedMilliseconds;
    if (pause > 0) await Future<void>.delayed(Duration(milliseconds: pause));

    if (!mounted || generation != _generation) return;
    setState(() => _thinking = false);
    if (reply != null) {
      final spoke = _reactToYourMove(reply);
      _lastBotReply = reply;
      _game.playUci(reply.move);
      if (!spoke) _reactToOwnMove(reply);
      if (reply.depth > 0) _botPrevScore = reply.score;
    }
  }

  /// About a thirtieth of the bot's time left, plus most of its increment.
  int _botTimeBudgetMs(ChessClock clock) =>
      clock.timeLeft(_botSide).inMilliseconds ~/ 30 +
      clock.control.increment * 700;

  /// Cancels any bot thinking that belongs to the current position.
  void _cancelThinking() {
    _generation++;
    _botPrevScore = null; // the position changed under the bot
    _thinking = false;
  }

  bool get _canUndo {
    if (!_game.canUndo) return false;
    // Against a bot you can only take back while one of your moves exists.
    return !_vsBot || _game.moves.any((m) => m.side == widget.humanSide);
  }

  void _undo() {
    if (!_canUndo) return;
    _cancelThinking();
    _game.undo();
    // Against a bot, also take back its reply so it is your turn again.
    while (_vsBot && _game.turn != widget.humanSide && _game.canUndo) {
      _game.undo();
    }
    setState(() {});
  }

  bool get _canHint =>
      !_game.isOver &&
      !_thinking &&
      !_hintLoading &&
      (!_vsBot || _game.turn == widget.humanSide);

  Future<void> _showHint() async {
    if (!_canHint) return;
    setState(() => _hintLoading = true);
    final movesBefore = _game.moves.length;
    final reply = await thinkInBackground(
      EngineRequest(
        startFen: _game.startFen,
        moves: _game.uciMoves,
        strength: const EngineStrength(maxDepth: 64, timeMs: 1000),
        seed: 0,
      ),
    );
    if (!mounted) return;
    setState(() {
      _hintLoading = false;
      // Only show it if the position hasn't changed while we were thinking.
      if (reply != null && _game.moves.length == movesBefore) {
        _hint = (reply.move.substring(0, 2), reply.move.substring(2, 4));
      }
    });
  }

  bool get _inProgress => _game.moves.isNotEmpty && !_game.isOver;

  Future<bool> _confirm(String title, String message, String action) =>
      confirmDialog(
        context,
        title: title,
        message: message,
        action: action,
        danger: action == 'Resign' || action == 'Leave',
      );

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _resign() async {
    final bot = _bot;
    final side = bot == null ? _game.turn : widget.humanSide;
    final ok = bot == null
        ? await _confirm(
            '${side.label} resigns?',
            '${side.opponent.label} will win the game.',
            'Resign',
          )
        : await _confirm(
            'Resign this game?',
            '${bot.name} will win the game.',
            'Resign',
          );
    if (ok) {
      _cancelThinking();
      _game.resign(side);
    }
  }

  Future<void> _offerDraw() async {
    final bot = _bot;
    if (bot == null) {
      if (await _confirm(
        'Agree to a draw?',
        'Both players agree to end the game as a draw.',
        'Draw',
      )) {
        _game.agreeDraw();
      }
      return;
    }
    if (!await _confirm(
      'Offer a draw?',
      'Ask ${bot.name} to end the game as a draw.',
      'Offer',
    )) {
      return;
    }
    // The bot accepts when it is losing, or when a long game is dead level.
    final score = _lastBotReply?.score ?? 0;
    final accepts =
        score <= -150 || (score.abs() <= 30 && _game.moves.length >= 60);
    if (accepts) {
      _cancelThinking();
      _botLastWords = botLine(bot.name, BotMoment.acceptsDraw, _random);
      _game.agreeDraw();
    } else {
      _botSays(BotMoment.declinesDraw);
    }
  }

  Future<void> _newGame() async {
    if (_inProgress &&
        !await _confirm(
          'Start a new game?',
          'The current game will be lost.',
          'New game',
        )) {
      return;
    }
    _cancelThinking();
    _lastBotReply = null;
    _resetBotMood();
    _clock?.reset();
    _game.newGame();
  }

  String _resultTitle(GameOutcome outcome) {
    final bot = _bot;
    if (bot == null || outcome.isDraw) return outcome.title;
    return outcome.winner == widget.humanSide ? 'You win!' : '${bot.name} wins';
  }

  Future<void> _showResult(GameOutcome outcome) {
    final bot = _bot;
    final mood = outcome.isDraw
        ? ResultMood.draw
        : !_vsBot
        ? ResultMood.win
        : outcome.winner == widget.humanSide
        ? ResultMood.win
        : ResultMood.loss;
    return showDialog<void>(
      context: context,
      builder: (context) => ResultDialog(
        title: _resultTitle(outcome),
        reason: outcome.reason.label,
        mood: mood,
        quote: bot == null ? null : _botLastWords,
        portrait: bot == null ? null : BotAvatar(bot: bot, size: 40),
        onReview: _game.moves.length >= 2 ? _openReview : null,
        onRematch: () {
          _cancelThinking();
          _lastBotReply = null;
          _resetBotMood();
          _clock?.reset();
          _game.newGame();
          _botSaysLater(BotMoment.greet, const Duration(milliseconds: 600));
        },
      ),
    );
  }

  Widget _playerBar(Side side, {required bool top}) {
    final bot = _bot;
    if (bot != null && side == _botSide) {
      return PlayerBar(
        game: _game,
        side: side,
        name: bot.name,
        subtitle: '~${bot.rating}',
        avatar: (ring) => BotAvatar(bot: bot, size: 44, ring: ring),
        thinking: _thinking,
        clock: _clock,
        message: _said[side],
        bubbleBelow: top,
      );
    }
    return PlayerBar(
      game: _game,
      side: side,
      name: _vsBot ? 'You' : side.label,
      clock: _clock,
      message: _said[side],
      bubbleBelow: top,
      onReact: () => _react(side),
    );
  }

  // ---- Talking ----

  void _say(Side side, String text) {
    _sayTimers[side]?.cancel();
    setState(() => _said[side] = text);
    _sayTimers[side] = Timer(const Duration(milliseconds: 3600), () {
      if (mounted && _said[side] == text) setState(() => _said.remove(side));
    });
  }

  /// The bot says something for [moment] (with probability [chance]).
  /// Returns whether it spoke.
  bool _botSays(BotMoment moment, {double chance = 1}) {
    final bot = _bot;
    if (bot == null || _random.nextDouble() > chance) return false;
    final line = botLine(bot.name, moment, _random);
    if (line == null) return false;
    _say(_botSide, line);
    return true;
  }

  void _botSaysLater(BotMoment moment, Duration delay, {double chance = 1}) {
    if (!_vsBot) return;
    _laterTimer?.cancel();
    _laterTimer = Timer(delay, () {
      if (mounted) _botSays(moment, chance: chance);
    });
  }

  /// Compares the bot's view now with its view after its last move: a big
  /// jump means you slipped, a big drop means you found something good.
  bool _reactToYourMove(EngineReply reply) {
    final prev = _botPrevScore;
    if (prev == null || reply.depth == 0) return false;
    final diff = reply.score - prev;
    if (diff >= 250) return _botSays(BotMoment.youBlundered, chance: 0.85);
    if (diff >= 110) return _botSays(BotMoment.youSlipped, chance: 0.35);
    if (diff <= -120) return _botSays(BotMoment.youPlayedWell, chance: 0.6);
    return false;
  }

  void _reactToOwnMove(EngineReply reply) {
    if (_game.isOver) return;
    final move = _game.lastMove;
    if (reply.depth > 0 &&
        reply.isMate &&
        reply.score > 0 &&
        _botSaidOnce.add(BotMoment.botSeesMate)) {
      _botSays(BotMoment.botSeesMate);
    } else if (reply.depth > 0 &&
        reply.score >= 300 &&
        _botSaidOnce.add(BotMoment.botWinning)) {
      _botSays(BotMoment.botWinning, chance: 0.8);
    } else if (reply.depth > 0 &&
        reply.score <= -300 &&
        _botSaidOnce.add(BotMoment.botLosing)) {
      _botSays(BotMoment.botLosing, chance: 0.8);
    } else if (move != null &&
        move.captured != null &&
        move.captured != PieceKind.pawn) {
      _botSays(BotMoment.botCaptures, chance: 0.35);
    } else if (_game.inCheck) {
      _botSays(BotMoment.botChecks, chance: 0.3);
    }
  }

  /// What the bot says when the game ends (shown in the result dialog).
  void _botFinalWords(GameOutcome outcome) {
    final bot = _bot;
    if (bot == null || outcome.reason == EndReason.agreement) return;
    final moment = outcome.isDraw
        ? BotMoment.draw
        : outcome.winner == _botSide
        ? BotMoment.botWins
        : BotMoment.botLoses;
    _botLastWords = botLine(bot.name, moment, _random);
  }

  Future<void> _react(Side side) async {
    final text = await showReactionPicker(context);
    if (text == null || !mounted) return;
    _say(side, text);
    if (_vsBot) {
      _botSaysLater(
        replyMomentFor(text),
        const Duration(milliseconds: 1300),
        chance: 0.75,
      );
    }
  }

  GameRecord? _lastRecord;

  void _saveGame(GameOutcome outcome) {
    if (_game.moves.isEmpty) return;
    final bot = _bot;
    final record = GameRecord(
      id: _gameId,
      playedAt: DateTime.now(),
      startFen: _game.startFen,
      moves: _game.uciMoves,
      white: bot == null
          ? 'White'
          : (widget.humanSide == Side.white ? 'You' : bot.name),
      black: bot == null
          ? 'Black'
          : (widget.humanSide == Side.black ? 'You' : bot.name),
      winner: outcome.winner,
      reason: outcome.reason,
      you: bot == null ? null : widget.humanSide,
      timeControl: widget.timeControl?.label,
    );
    _lastRecord = record;
    _settings.history.add(record);
  }

  void _openReview() {
    final record = _lastRecord;
    if (record == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ReviewScreen(record: record)),
    );
  }

  void _resetBotMood() {
    _gameId = DateTime.now().millisecondsSinceEpoch.toString();
    _laterTimer?.cancel();
    _botPrevScore = null;
    _botSaidOnce.clear();
    _botLastWords = null;
  }

  /// The opening being played, while the game is still in the book.
  String? _openingName() {
    if (_game.startFen != ChessGame.standardStart || _game.moves.isEmpty) {
      return null;
    }
    return OpeningBook.name(_game.uciMoves)?.name;
  }

  Widget _coachView() {
    final ply = _coachPly;
    if (!_settings.coachTips || ply == null || ply >= _game.moves.length) {
      return const SizedBox.shrink();
    }
    final move = _game.moves[ply];
    final canRetry = _game.canUndo; // not after a resignation or agreed draw
    return CoachBubble(
      note: _coachNote,
      busyWith: move.san,
      who: _vsBot ? null : move.side.label,
      onTryAgain: canRetry ? () => _retryCoachedMove(showBest: false) : null,
      onShowBest: canRetry ? () => _retryCoachedMove(showBest: true) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bot = _bot;
    final subtitle = [
      if (bot != null) bot.level else 'Two players, one phone',
      if (widget.timeControl case final t?) t.label,
    ].join(' · ');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (!_inProgress ||
            await _confirm(
              'Leave the game?',
              'The current game will be lost.',
              'Leave',
            )) {
          navigator.pop();
        }
      },
      child: Scaffold(
        body: GameBackdrop(
          glow: bot?.colors.last ?? AppColors.pass,
          child: SafeArea(
            child: Column(
              children: [
                GameHeader(
                  title: bot == null ? 'Pass & Play' : 'vs ${bot.name}',
                  subtitle: subtitle,
                  actions: [
                    GameIconButton(
                      tooltip: 'Coach tips',
                      icon: Icons.school_rounded,
                      active: _settings.coachTips,
                      size: 40,
                      onPressed: _toggleCoach,
                    ),
                    GameIconButton(
                      tooltip: 'Flip board',
                      icon: Icons.swap_vert_rounded,
                      size: 40,
                      onPressed: () => setState(() => _flipped = !_flipped),
                    ),
                    GameIconButton(
                      tooltip: 'Settings',
                      icon: Icons.tune_rounded,
                      size: 40,
                      onPressed: _openSettings,
                    ),
                  ],
                ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: _game,
                    builder: (context, _) => _table(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _table(BuildContext context) {
    // In Pass & Play the board can turn so the player to move is at the
    // bottom; the flip button still swaps it the other way.
    final autoFlip =
        !_vsBot &&
        SettingsScope.of(context).autoFlip &&
        _game.turn == Side.black;
    final flipped = _flipped != autoFlip;
    final top = flipped ? Side.white : Side.black;
    final opening = _openingName();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _playerBar(top, top: true),
          ),
          const SizedBox(height: 10),
          ChessBoard(
            game: _game,
            flipped: flipped,
            playableSide: _vsBot ? widget.humanSide : null,
            hint: _hint,
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _playerBar(top.opponent, top: false),
          ),
          const SizedBox(height: 12),
          MoveList(moves: _game.moves),
          if (opening != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.menu_book_rounded,
                    size: 14,
                    color: AppColors.gold,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      opening,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 10, bottom: 10),
              child: _coachView(),
            ),
          ),
          GameDock(
            children: [
              DockButton(
                icon: Icons.undo_rounded,
                label: 'Undo',
                onTap: _canUndo ? _undo : null,
              ),
              if (_game.isOver &&
                  _lastRecord != null &&
                  _game.moves.length >= 2)
                DockButton(
                  icon: Icons.insights_rounded,
                  label: 'Review',
                  active: true,
                  onTap: _openReview,
                )
              else
                DockButton(
                  icon: Icons.lightbulb_outline_rounded,
                  label: _hintLoading ? 'Thinking' : 'Hint',
                  active: _hint != null,
                  onTap: _canHint ? _showHint : null,
                ),
              DockButton(
                icon: Icons.handshake_outlined,
                label: 'Draw',
                onTap: _game.isOver ? null : _offerDraw,
              ),
              DockButton(
                icon: Icons.flag_outlined,
                label: 'Resign',
                onTap: _game.isOver ? null : _resign,
              ),
              DockButton(
                icon: Icons.add_rounded,
                label: 'New',
                onTap: _newGame,
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}
