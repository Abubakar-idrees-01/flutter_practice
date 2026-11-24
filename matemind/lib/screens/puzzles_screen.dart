import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../board/chess_board.dart';
import '../feedback/game_feedback.dart';
import '../game/chess_game.dart';
import '../puzzles/puzzles.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';

/// Rated puzzles: find the winning moves. The opponent's move that sets up
/// each puzzle is played first, then it is your turn.
class PuzzlesScreen extends StatefulWidget {
  const PuzzlesScreen({super.key, this.bank});

  /// Puzzles to use (tests pass a small set); loaded from the app otherwise.
  final PuzzleBank? bank;

  @override
  State<PuzzlesScreen> createState() => _PuzzlesScreenState();
}

enum _State { loading, setup, yourMove, opponent, wrong, solved, failed, showing }

class _PuzzlesScreenState extends State<PuzzlesScreen> {
  final _random = Random();
  PuzzleBank? _bank;
  Puzzle? _puzzle;
  ChessGame? _game;
  _State _state = _State.loading;
  Timer? _timer;
  late AppSettings _settings;
  late GameFeedback _feedback;

  /// Set once the rating has been updated for this puzzle.
  bool _rated = false;
  bool _clean = true; // no mistakes and no hint so far
  int? _ratingChange;
  (String, String)? _arrow;
  Side _solver = Side.white;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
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
    _game?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final bank = widget.bank ?? await PuzzleBank.load();
    if (!mounted) return;
    _bank = bank;
    _nextPuzzle();
  }

  void _nextPuzzle() {
    final bank = _bank;
    if (bank == null) return;
    _timer?.cancel();
    final puzzle = bank.next(_settings.puzzleRating, _settings.seenPuzzles, _random);
    _game?.dispose();
    final game = ChessGame(fen: puzzle.fen);
    setState(() {
      _puzzle = puzzle;
      _game = game;
      _rated = false;
      _clean = true;
      _ratingChange = null;
      _arrow = null;
      _solver = game.turn.opponent;
      _state = _State.setup;
    });
    // Show the starting position for a moment, then the opponent's move.
    _timer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      game.playUci(puzzle.moves.first);
      _feedback.moved(game);
      setState(() => _state = _State.yourMove);
    });
  }

  void _onMoved() {
    final game = _game!;
    final puzzle = _puzzle!;
    final index = game.moves.length - 1; // index into puzzle.moves
    final played = game.moves.last.uci;
    _arrow = null;
    // Any checkmate counts, even if it isn't the listed move.
    final correct = played == puzzle.moves[index] ||
        game.outcome?.reason == EndReason.checkmate;
    if (!correct) {
      _feedback.lowTime();
      _finishRating(solved: false);
      setState(() => _state = _State.wrong);
      _timer = Timer(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        game.undo();
        setState(() => _state = _State.failed);
      });
      return;
    }
    _feedback.moved(game);
    if (index + 1 >= puzzle.moves.length || game.isOver) {
      _finishRating(solved: _clean);
      _feedback.ended(GameOutcome(EndReason.checkmate, _solver), me: _solver);
      setState(() => _state = _State.solved);
      return;
    }
    setState(() => _state = _State.opponent);
    _timer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      game.playUci(puzzle.moves[index + 1]);
      _feedback.moved(game);
      setState(() => _state = _State.yourMove);
    });
  }

  void _finishRating({required bool solved}) {
    if (_rated) return;
    _rated = true;
    final puzzle = _puzzle!;
    final before = _settings.puzzleRating;
    final after = newPuzzleRating(
      player: before,
      puzzle: puzzle.rating,
      solved: solved,
      played: _settings.puzzlesPlayed,
    );
    _settings.recordPuzzle(puzzle.id, after, solved: solved);
    _ratingChange = after - before;
  }

  void _hint() {
    final game = _game!;
    final move = _puzzle!.moves[game.moves.length];
    _clean = false;
    setState(() => _arrow = (move.substring(0, 2), move.substring(2, 4)));
  }

  void _retry() => setState(() => _state = _State.yourMove);

  /// Plays the rest of the solution slowly.
  void _showSolution() {
    _finishRating(solved: false);
    final game = _game!;
    final puzzle = _puzzle!;
    setState(() => _state = _State.showing);
    void step() {
      if (!mounted) return;
      final i = game.moves.length;
      if (i >= puzzle.moves.length) {
        setState(() {
          _arrow = null;
          _state = _State.solved;
        });
        return;
      }
      game.playUci(puzzle.moves[i]);
      _feedback.moved(game);
      setState(() {});
      _timer = Timer(const Duration(milliseconds: 800), step);
    }

    step();
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final puzzle = _puzzle;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Puzzles'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: _Chip(
                icon: Icons.trending_up_rounded,
                text: '${_settings.puzzleRating}',
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: game == null || puzzle == null
            ? const Center(child: CircularProgressIndicator(color: AppColors.gold))
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                children: [
                  _statusCard(puzzle),
                  const SizedBox(height: 10),
                  ChessBoard(
                    game: game,
                    flipped: _solver == Side.black,
                    playableSide: _solver,
                    interactive: _state == _State.yourMove,
                    onMoved: _onMoved,
                    hint: _arrow,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Chip(
                        icon: Icons.local_fire_department_rounded,
                        text: 'Streak ${_settings.puzzleStreak}',
                      ),
                      _Chip(icon: Icons.emoji_events_outlined, text: 'Best ${_settings.bestStreak}'),
                      if (_rated) _Chip(icon: Icons.extension_rounded, text: 'Puzzle ${puzzle.rating}'),
                    ],
                  ),
                  if (_state == _State.solved && puzzle.themes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final t in puzzle.themes)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(themeLabel(t),
                                style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  _buttons(),
                ],
              ),
      ),
    );
  }

  Widget _statusCard(Puzzle puzzle) {
    final change = _ratingChange;
    final changeText = change == null ? '' : ' (${change >= 0 ? '+' : '−'}${change.abs()})';
    final (IconData icon, Color color, String title, String detail) = switch (_state) {
      _State.loading || _State.setup => (
          Icons.visibility_rounded,
          AppColors.textMuted,
          'Watch the last move…',
          'Then find the best reply for ${_solver.label}.',
        ),
      _State.yourMove => (
          Icons.touch_app_rounded,
          AppColors.gold,
          'Your move as ${_solver.label}',
          puzzle.solverMoves > 1
              ? 'Find the best move. The puzzle is ${puzzle.solverMoves} moves long.'
              : 'Find the best move.',
        ),
      _State.opponent => (Icons.check_rounded, AppColors.success, 'Correct!', 'Keep going…'),
      _State.wrong => (Icons.close_rounded, AppColors.danger, 'Not this one', 'Taking it back…'),
      _State.failed => (
          Icons.refresh_rounded,
          AppColors.danger,
          'Puzzle failed$changeText',
          'Try again, or see the solution.',
        ),
      _State.showing => (Icons.play_circle_rounded, AppColors.gold, 'Solution', 'Watch the moves.'),
      _State.solved => (
          Icons.emoji_events_rounded,
          _clean && change != null && change >= 0 ? AppColors.success : AppColors.gold,
          _clean ? 'Solved!$changeText' : 'Done$changeText',
          _clean ? 'Great calculation.' : 'Next time, try without help.',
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
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: color)),
                const SizedBox(height: 2),
                Text(detail, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buttons() {
    final done = _state == _State.solved;
    final failed = _state == _State.failed;
    return Row(
      children: [
        if (_state == _State.yourMove)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _arrow == null ? _hint : null,
              icon: const Icon(Icons.lightbulb_outline_rounded),
              label: const Text('Hint'),
            ),
          ),
        if (failed) ...[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _retry,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Try again'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _showSolution,
              icon: const Icon(Icons.visibility_rounded),
              label: const Text('Solution'),
            ),
          ),
        ],
        if (done || _state == _State.yourMove || failed) const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            onPressed: done || failed || _state == _State.yourMove ? _skipOrNext : null,
            child: Text(done ? 'Next puzzle' : 'Skip'),
          ),
        ),
      ],
    );
  }

  void _skipOrNext() {
    if (_state != _State.solved) _finishRating(solved: false);
    _nextPuzzle();
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.gold),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
