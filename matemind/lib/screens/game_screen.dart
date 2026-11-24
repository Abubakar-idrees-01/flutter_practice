import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../board/chess_board.dart';
import '../engine/engine.dart';
import '../game/bots.dart';
import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'settings_screen.dart';
import 'widgets/move_list.dart';
import 'widgets/player_bar.dart';

/// A game on this phone: Pass & Play (no [bot]) or against a computer bot.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, this.bot, this.humanSide = Side.white});

  /// The computer opponent, or null for two players sharing the phone.
  final Bot? bot;

  /// Which colour the person plays against the bot.
  final Side humanSide;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final _game = ChessGame();
  final _random = Random();
  late bool _flipped = widget.bot != null && widget.humanSide == Side.black;
  bool _resultShown = false;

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeBotMove());
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _game.dispose();
    super.dispose();
  }

  void _onGameChanged() {
    _hint = null;
    final outcome = _game.outcome;
    if (outcome == null) {
      _resultShown = false; // an undo can bring a finished game back
    } else if (!_resultShown) {
      _resultShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showResult(outcome);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeBotMove());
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
    final reply = await thinkInBackground(
      EngineRequest(
        startFen: _game.startFen,
        moves: _game.uciMoves,
        strength: bot.strength,
        seed: _random.nextInt(1 << 30),
      ),
    );
    // A short pause feels like a person thinking, even for instant bots.
    final pause = 500 + _random.nextInt(400) - watch.elapsedMilliseconds;
    if (pause > 0) await Future<void>.delayed(Duration(milliseconds: pause));

    if (!mounted || generation != _generation) return;
    setState(() => _thinking = false);
    if (reply != null) {
      _lastBotReply = reply;
      _game.playUci(reply.move);
      HapticFeedback.selectionClick();
    }
  }

  /// Cancels any bot thinking that belongs to the current position.
  void _cancelThinking() {
    _generation++;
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

  Future<bool> _confirm(String title, String message, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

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
      _game.agreeDraw();
    } else {
      _toast('${bot.name} declines the draw.');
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
    _game.newGame();
  }

  String _resultTitle(GameOutcome outcome) {
    final bot = _bot;
    if (bot == null || outcome.isDraw) return outcome.title;
    return outcome.winner == widget.humanSide ? 'You win!' : '${bot.name} wins';
  }

  Future<void> _showResult(GameOutcome outcome) {
    final won = _vsBot && outcome.winner == widget.humanSide;
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          outcome.isDraw
              ? Icons.handshake_rounded
              : (_vsBot && !won)
              ? Icons.sentiment_neutral_rounded
              : Icons.emoji_events_rounded,
          color: AppColors.gold,
          size: 48,
        ),
        title: Text(_resultTitle(outcome), textAlign: TextAlign.center),
        content: Text(
          outcome.reason.label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 16),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('View board'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              _cancelThinking();
              _lastBotReply = null;
              _game.newGame();
            },
            child: const Text('Rematch'),
          ),
        ],
      ),
    );
  }

  Widget _playerBar(Side side) {
    final bot = _bot;
    if (bot != null && side == _botSide) {
      return PlayerBar(
        game: _game,
        side: side,
        name: '${bot.name} · ${bot.level}',
        avatar: BotAvatar(bot: bot),
        thinking: _thinking,
      );
    }
    return PlayerBar(
      game: _game,
      side: side,
      name: _vsBot ? 'You' : side.label,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bot = _bot;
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
        appBar: AppBar(
          title: Text(bot == null ? 'Pass & Play' : 'vs ${bot.name}'),
          actions: [
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
            IconButton(
              tooltip: 'Flip board',
              icon: const Icon(Icons.swap_vert_rounded),
              onPressed: () => setState(() => _flipped = !_flipped),
            ),
          ],
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _game,
            builder: (context, _) {
              // In Pass & Play the board can turn so the player to move is at
              // the bottom; the flip button still swaps it the other way.
              final autoFlip =
                  !_vsBot &&
                  SettingsScope.of(context).autoFlip &&
                  _game.turn == Side.black;
              final flipped = _flipped != autoFlip;
              final top = flipped ? Side.white : Side.black;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    _playerBar(top),
                    const SizedBox(height: 10),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black54,
                            blurRadius: 24,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ChessBoard(
                        game: _game,
                        flipped: flipped,
                        playableSide: _vsBot ? widget.humanSide : null,
                        hint: _hint,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _playerBar(top.opponent),
                    const SizedBox(height: 12),
                    MoveList(moves: _game.moves),
                    const Spacer(),
                    _Actions(
                      buttons: [
                        _ActionButton(
                          icon: Icons.undo_rounded,
                          label: 'Undo',
                          onTap: _canUndo ? _undo : null,
                        ),
                        _ActionButton(
                          icon: Icons.lightbulb_outline_rounded,
                          label: _hintLoading ? 'Thinking' : 'Hint',
                          onTap: _canHint ? _showHint : null,
                        ),
                        _ActionButton(
                          icon: Icons.handshake_outlined,
                          label: 'Draw',
                          onTap: _game.isOver ? null : _offerDraw,
                        ),
                        _ActionButton(
                          icon: Icons.flag_outlined,
                          label: 'Resign',
                          onTap: _game.isOver ? null : _resign,
                        ),
                        _ActionButton(
                          icon: Icons.add_rounded,
                          label: 'New',
                          onTap: _newGame,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.buttons});

  final List<_ActionButton> buttons;

  @override
  Widget build(BuildContext context) {
    return Row(children: [for (final b in buttons) Expanded(child: b)]);
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null
        ? AppColors.textMuted.withValues(alpha: 0.4)
        : AppColors.text;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
