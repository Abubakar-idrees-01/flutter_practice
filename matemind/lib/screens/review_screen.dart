import 'package:flutter/material.dart';

import '../board/chess_board.dart';
import '../coach/coach.dart';
import '../coach/review.dart';
import '../game/chess_game.dart';
import '../game/game_history.dart';
import '../theme/app_theme.dart';
import 'widgets/coach_bubble.dart';
import 'widgets/eval_graph.dart';
import 'widgets/move_list.dart';

/// Goes through a finished game move by move with the coach's comments,
/// accuracy for both players and a graph of who was better.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.record});

  final GameRecord record;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final ChessGame _game = ChessGame(fen: widget.record.startFen);
  GameReview? _review;
  int _done = 0;
  bool _disposed = false;

  /// How many moves are on the board (0 = start position).
  int _ply = 0;

  /// Show the position before the move with the better move as an arrow.
  bool _showBest = false;

  List<String> get _moves => widget.record.moves;

  @override
  void initState() {
    super.initState();
    _goTo(_moves.length);
    _analyse();
  }

  @override
  void dispose() {
    _disposed = true;
    _game.dispose();
    super.dispose();
  }

  Future<void> _analyse() async {
    final review = await reviewGame(
      startFen: widget.record.startFen,
      moves: _moves,
      cancelled: () => _disposed,
      onProgress: (done) {
        if (mounted) setState(() => _done = done);
      },
    );
    if (!mounted || review == null) return;
    setState(() {
      _review = review;
      // Start at the first big mistake, if any — that is where the lesson is.
      final firstBad = review.notes.indexWhere((n) => n.quality.index >= MoveQuality.mistake.index);
      _goTo(firstBad >= 0 ? firstBad + 1 : _moves.length);
    });
  }

  void _goTo(int ply) {
    ply = ply.clamp(0, _moves.length);
    _showBest = false;
    if (ply == _game.moves.length + 1) {
      _game.playUci(_moves[ply - 1]);
    } else if (ply == _game.moves.length - 1) {
      _game.undo();
    } else if (ply != _game.moves.length) {
      _game.newGame();
      for (var i = 0; i < ply; i++) {
        _game.playUci(_moves[i]);
      }
    }
    setState(() => _ply = ply);
  }

  void _toggleBest() {
    final note = _noteForCurrent;
    if (note == null || note.best == null) return;
    setState(() {
      _showBest = !_showBest;
      if (_showBest) {
        _game.undo();
      } else {
        _game.playUci(_moves[_ply - 1]);
      }
    });
  }

  CoachNote? get _noteForCurrent {
    final review = _review;
    if (review == null || _ply == 0) return null;
    return review.notes[_ply - 1];
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final review = _review;
    final note = _noteForCurrent;
    final best = note?.best;
    final flipped = record.you == Side.black;
    return Scaffold(
      appBar: AppBar(title: const Text('Game review')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          children: [
            if (review == null)
              _Progress(done: _done, total: _moves.length)
            else ...[
              _Summary(record: record, review: review),
              const SizedBox(height: 10),
              EvalGraph(
                scores: review.whiteScores(),
                marks: [for (final n in review.notes) n.quality],
                selected: _ply - 1,
                onSelect: (i) => _goTo(i + 1),
              ),
            ],
            const SizedBox(height: 10),
            ChessBoard(
              game: _game,
              flipped: flipped,
              interactive: false,
              hint: _showBest && best != null ? (best.substring(0, 2), best.substring(2, 4)) : null,
            ),
            const SizedBox(height: 10),
            MoveList(
              moves: [
                for (var i = 0; i < _moves.length; i++) _playedMoves[i],
              ],
              selected: _ply == 0 ? -1 : _ply - 1,
              onTap: (i) => _goTo(i + 1),
              marks: review?.notes.map((n) => n.quality).toList(),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: 'Start',
                  onPressed: _ply > 0 ? () => _goTo(0) : null,
                  icon: const Icon(Icons.first_page_rounded, size: 30),
                ),
                IconButton(
                  tooltip: 'Previous move',
                  onPressed: _ply > 0 ? () => _goTo(_ply - 1) : null,
                  icon: const Icon(Icons.chevron_left_rounded, size: 34),
                ),
                IconButton(
                  tooltip: 'Next move',
                  onPressed: _ply < _moves.length ? () => _goTo(_ply + 1) : null,
                  icon: const Icon(Icons.chevron_right_rounded, size: 34),
                ),
                IconButton(
                  tooltip: 'End',
                  onPressed: _ply < _moves.length ? () => _goTo(_moves.length) : null,
                  icon: const Icon(Icons.last_page_rounded, size: 30),
                ),
              ],
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              CoachBubble(
                note: note,
                busyWith: null,
                who: record.nameOf(review!.moverOf(_ply - 1)),
              ),
              if (!note.playedBest)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: OutlinedButton.icon(
                    onPressed: _toggleBest,
                    icon: Icon(_showBest ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                    label: Text(_showBest ? 'Back to the game move' : 'Show ${note.bestSan} on the board'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// The moves with their notation, worked out once.
  late final List<PlayedMove> _playedMoves = () {
    final g = ChessGame(fen: widget.record.startFen);
    for (final m in _moves) {
      g.playUci(m);
    }
    final list = g.moves;
    g.dispose();
    return list;
  }();
}

class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.school_rounded, color: AppColors.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Coach is reviewing the game… $done / $total',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 1 : done / total,
              minHeight: 6,
              color: AppColors.gold,
              backgroundColor: AppColors.surfaceHigh,
            ),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.record, required this.review});

  final GameRecord record;
  final GameReview review;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          Text(
            '${record.white}  ${record.score}  ${record.black}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          Text(
            record.reason.label,
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _SideColumn(side: Side.white, record: record, review: review)),
              Container(width: 1, height: 150, color: AppColors.outline),
              Expanded(child: _SideColumn(side: Side.black, record: record, review: review)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SideColumn extends StatelessWidget {
  const _SideColumn({required this.side, required this.record, required this.review});

  final Side side;
  final GameRecord record;
  final GameReview review;

  @override
  Widget build(BuildContext context) {
    final counts = review.counts(side);
    return Column(
      children: [
        Text(
          record.nameOf(side),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
        ),
        Text(
          '${review.accuracy(side).toStringAsFixed(1)}%',
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.text),
        ),
        const Text('accuracy', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        const SizedBox(height: 8),
        for (final q in MoveQuality.values)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 1),
            child: Row(
              children: [
                Icon(q.icon, size: 15, color: q.color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(q.label, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                ),
                Text(
                  '${counts[q]}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: q.color),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
