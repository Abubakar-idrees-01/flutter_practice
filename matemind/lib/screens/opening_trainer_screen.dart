import 'dart:async';

import 'package:flutter/material.dart';

import '../board/chess_board.dart';
import '../feedback/game_feedback.dart';
import '../game/chess_game.dart';
import '../openings/openings.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'widgets/move_list.dart';

/// Play through an opening line: the app makes the other side's moves and
/// you find yours. A wrong move is taken back; after two tries the right
/// move is shown as an arrow.
class OpeningTrainerScreen extends StatefulWidget {
  const OpeningTrainerScreen({super.key, required this.opening});

  final Opening opening;

  @override
  State<OpeningTrainerScreen> createState() => _OpeningTrainerScreenState();
}

enum _Status { yourMove, waiting, wrong, done }

class _OpeningTrainerScreenState extends State<OpeningTrainerScreen> {
  final _game = ChessGame();
  late GameFeedback _feedback;
  late AppSettings _settings;
  Timer? _timer;
  _Status _status = _Status.waiting;
  int _wrongTries = 0;

  Opening get _o => widget.opening;
  Side get _me => _o.side;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _next());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settings = SettingsScope.of(context);
    _feedback = GameFeedback(_settings);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _game.dispose();
    super.dispose();
  }

  /// Decides what happens next: the line is finished, the app plays the
  /// other side's book move, or it is your turn.
  void _next() {
    if (!mounted) return;
    final step = _game.moves.length;
    if (step >= _o.moves.length) {
      _settings.markOpeningLearned(_o.name);
      _feedback.ended(GameOutcome(EndReason.agreement, _me), me: _me);
      setState(() => _status = _Status.done);
      return;
    }
    if (_game.turn != _me) {
      setState(() => _status = _Status.waiting);
      _timer = Timer(const Duration(milliseconds: 550), () {
        if (!mounted) return;
        _game.playUci(_o.moves[step]);
        _feedback.moved(_game);
        _next();
      });
      return;
    }
    setState(() {
      _status = _Status.yourMove;
      _wrongTries = 0;
    });
  }

  void _onMoved() {
    final step = _game.moves.length - 1;
    final played = _game.moves.last.uci;
    if (played == _o.moves[step]) {
      _feedback.moved(_game);
      _next();
      return;
    }
    // Not the book move: show it was wrong, then take it back.
    _wrongTries++;
    setState(() => _status = _Status.wrong);
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      _game.undo();
      setState(() => _status = _Status.yourMove);
    });
  }

  void _restart() {
    _timer?.cancel();
    _game.newGame();
    _next();
  }

  (String, String)? get _arrow {
    if (_status != _Status.yourMove || _wrongTries < 2) return null;
    final m = _o.moves[_game.moves.length];
    return (m.substring(0, 2), m.substring(2, 4));
  }

  @override
  Widget build(BuildContext context) {
    final total = _o.moves.length;
    return Scaffold(
      appBar: AppBar(title: Text(_o.name)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _game,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            children: [
              Text(
                _o.idea,
                style: const TextStyle(fontSize: 14.5, color: AppColors.textMuted, height: 1.35),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _game.moves.length / total,
                  minHeight: 6,
                  color: AppColors.gold,
                  backgroundColor: AppColors.surfaceHigh,
                ),
              ),
              const SizedBox(height: 10),
              ChessBoard(
                game: _game,
                flipped: _me == Side.black,
                playableSide: _me,
                interactive: _status == _Status.yourMove,
                onMoved: _onMoved,
                hint: _arrow,
              ),
              const SizedBox(height: 10),
              MoveList(moves: _game.moves),
              const SizedBox(height: 12),
              _StatusCard(status: _status, wrongTries: _wrongTries, side: _me, name: _o.name),
              if (_status == _Status.done) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _restart,
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('Practice again'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.status,
    required this.wrongTries,
    required this.side,
    required this.name,
  });

  final _Status status;
  final int wrongTries;
  final Side side;
  final String name;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color, String text) = switch (status) {
      _Status.yourMove when wrongTries >= 2 => (
          Icons.lightbulb_rounded,
          AppColors.gold,
          'Follow the arrow — that is the book move.',
        ),
      _Status.yourMove when wrongTries == 1 => (
          Icons.refresh_rounded,
          AppColors.gold,
          'Not quite. Try another move.',
        ),
      _Status.yourMove => (
          Icons.touch_app_rounded,
          AppColors.text,
          'Your move as ${side.label}. What does the $name play here?',
        ),
      _Status.waiting => (Icons.hourglass_top_rounded, AppColors.textMuted, 'Opponent is moving…'),
      _Status.wrong => (Icons.close_rounded, AppColors.danger, 'That is not the book move.'),
      _Status.done => (
          Icons.emoji_events_rounded,
          AppColors.success,
          'Line complete! You know the main line of the $name.',
        ),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, height: 1.3))),
        ],
      ),
    );
  }
}
