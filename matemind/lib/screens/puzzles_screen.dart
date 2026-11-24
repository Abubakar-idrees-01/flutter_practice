import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../board/chess_board.dart';
import '../feedback/game_feedback.dart';
import '../game/chess_game.dart';
import '../puzzles/puzzles.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import '../ui/kit.dart';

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
    return GameScaffold(
      title: 'Puzzles',
      subtitle: puzzle == null || !_rated ? null : 'Puzzle rated ${puzzle.rating}',
      glow: AppColors.train,
      body: game == null || puzzle == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.train))
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: [
                _stats(),
                const SizedBox(height: 12),
                _statusCard(puzzle),
                const SizedBox(height: 12),
                ChessBoard(
                  game: game,
                  flipped: _solver == Side.black,
                  playableSide: _solver,
                  interactive: _state == _State.yourMove,
                  onMoved: _onMoved,
                  hint: _arrow,
                ),
                if (_state == _State.solved && puzzle.themes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final t in puzzle.themes) Tag(themeLabel(t), color: AppColors.train)],
                  ),
                ],
                const SizedBox(height: 16),
                _buttons(),
              ],
            ),
    );
  }

  /// Rating, streak and best streak in one strip.
  Widget _stats() {
    Widget stat(IconData icon, String value, String label, Color color) => Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: AppText.numbers(18)),
              Text(label.toUpperCase(), style: AppText.eyebrow.copyWith(fontSize: 9.5)),
            ],
          ),
        ],
      ),
    );
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 10),
      radius: 16,
      child: Row(
        children: [
          stat(Icons.trending_up_rounded, '${_settings.puzzleRating}', 'Rating', AppColors.train),
          Container(width: 1, height: 28, color: AppColors.outline),
          stat(Icons.local_fire_department_rounded, '${_settings.puzzleStreak}', 'Streak', AppColors.gold),
          Container(width: 1, height: 28, color: AppColors.outline),
          stat(Icons.emoji_events_rounded, '${_settings.bestStreak}', 'Best', AppColors.textMuted),
        ],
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
          AppColors.train,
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
    return StatusCard(icon: icon, color: color, title: title, detail: detail);
  }

  Widget _buttons() {
    final done = _state == _State.solved;
    final failed = _state == _State.failed;
    return Row(
      children: [
        if (_state == _State.yourMove)
          Expanded(
            child: GameButton(
              label: 'Hint',
              icon: Icons.lightbulb_outline_rounded,
              style: GameButtonStyle.secondary,
              onPressed: _arrow == null ? _hint : null,
            ),
          ),
        if (failed) ...[
          Expanded(
            child: GameButton(
              label: 'Retry',
              icon: Icons.replay_rounded,
              style: GameButtonStyle.secondary,
              onPressed: _retry,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GameButton(
              label: 'Solution',
              style: GameButtonStyle.secondary,
              onPressed: _showSolution,
            ),
          ),
        ],
        if (done || _state == _State.yourMove || failed) const SizedBox(width: 10),
        Expanded(
          child: GameButton(
            label: done ? 'Next puzzle' : 'Skip',
            icon: done ? Icons.arrow_forward_rounded : null,
            color: done ? AppColors.train : null,
            style: done ? GameButtonStyle.primary : GameButtonStyle.secondary,
            onPressed: done || failed || _state == _State.yourMove ? _skipOrNext : null,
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
