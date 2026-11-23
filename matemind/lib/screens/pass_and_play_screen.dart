import 'package:flutter/material.dart';

import '../board/chess_board.dart';
import '../game/chess_game.dart';
import '../theme/app_theme.dart';
import 'widgets/move_list.dart';
import 'widgets/player_bar.dart';

/// Two players sharing one phone.
class PassAndPlayScreen extends StatefulWidget {
  const PassAndPlayScreen({super.key});

  @override
  State<PassAndPlayScreen> createState() => _PassAndPlayScreenState();
}

class _PassAndPlayScreenState extends State<PassAndPlayScreen> {
  final _game = ChessGame();
  bool _flipped = false;
  bool _resultShown = false;

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _game.dispose();
    super.dispose();
  }

  void _onGameChanged() {
    final outcome = _game.outcome;
    if (outcome == null) {
      _resultShown = false; // an undo can bring a finished game back
    } else if (!_resultShown) {
      _resultShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showResult(outcome);
      });
    }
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

  Future<void> _resign() async {
    final side = _game.turn;
    if (await _confirm('${side.label} resigns?', '${side.opponent.label} will win the game.',
        'Resign')) {
      _game.resign(side);
    }
  }

  Future<void> _offerDraw() async {
    if (await _confirm('Agree to a draw?', 'Both players agree to end the game as a draw.',
        'Draw')) {
      _game.agreeDraw();
    }
  }

  Future<void> _newGame() async {
    if (_inProgress &&
        !await _confirm('Start a new game?', 'The current game will be lost.', 'New game')) {
      return;
    }
    _game.newGame();
  }

  Future<void> _showResult(GameOutcome outcome) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          outcome.isDraw ? Icons.handshake_rounded : Icons.emoji_events_rounded,
          color: AppColors.gold,
          size: 48,
        ),
        title: Text(outcome.title, textAlign: TextAlign.center),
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
              _game.newGame();
            },
            child: const Text('Rematch'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (!_inProgress ||
            await _confirm('Leave the game?', 'The current game will be lost.', 'Leave')) {
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Pass & Play'),
          actions: [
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
              final top = _flipped ? Side.white : Side.black;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    PlayerBar(game: _game, side: top, name: top.label),
                    const SizedBox(height: 10),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 8)),
                        ],
                      ),
                      child: ChessBoard(game: _game, flipped: _flipped),
                    ),
                    const SizedBox(height: 10),
                    PlayerBar(game: _game, side: top.opponent, name: top.opponent.label),
                    const SizedBox(height: 12),
                    MoveList(moves: _game.moves),
                    const Spacer(),
                    _Actions(
                      canUndo: _game.canUndo,
                      inProgress: !_game.isOver,
                      onUndo: _game.undo,
                      onDraw: _offerDraw,
                      onResign: _resign,
                      onNewGame: _newGame,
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
  const _Actions({
    required this.canUndo,
    required this.inProgress,
    required this.onUndo,
    required this.onDraw,
    required this.onResign,
    required this.onNewGame,
  });

  final bool canUndo;
  final bool inProgress;
  final VoidCallback onUndo;
  final VoidCallback onDraw;
  final VoidCallback onResign;
  final VoidCallback onNewGame;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final button in [
          _ActionButton(icon: Icons.undo_rounded, label: 'Undo', onTap: canUndo ? onUndo : null),
          _ActionButton(
            icon: Icons.handshake_outlined,
            label: 'Draw',
            onTap: inProgress ? onDraw : null,
          ),
          _ActionButton(
            icon: Icons.flag_outlined,
            label: 'Resign',
            onTap: inProgress ? onResign : null,
          ),
          _ActionButton(icon: Icons.add_rounded, label: 'New game', onTap: onNewGame),
        ])
          Expanded(child: button),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? AppColors.textMuted.withValues(alpha: 0.4) : AppColors.text;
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
