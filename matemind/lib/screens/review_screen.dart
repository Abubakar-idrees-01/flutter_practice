import 'package:flutter/material.dart';

import '../board/chess_board.dart';
import '../coach/coach.dart';
import '../coach/review.dart';
import '../game/chess_game.dart';
import '../game/game_history.dart';
import '../game/bots.dart';
import '../theme/app_theme.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import 'widgets/player_bar.dart';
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
    return GameScaffold(
      title: 'Game review',
      subtitle: '${record.white} vs ${record.black} · ${record.reason.label}',
      glow: AppColors.pass,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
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
          const SizedBox(height: 12),
          ChessBoard(
            game: _game,
            flipped: flipped,
            interactive: false,
            hint: _showBest && best != null ? (best.substring(0, 2), best.substring(2, 4)) : null,
          ),
          const SizedBox(height: 12),
          MoveList(
            moves: [for (var i = 0; i < _moves.length; i++) _playedMoves[i]],
            selected: _ply == 0 ? -1 : _ply - 1,
            onTap: (i) => _goTo(i + 1),
            marks: review?.notes.map((n) => n.quality).toList(),
          ),
          const SizedBox(height: 10),
          GameDock(
            children: [
              DockButton(icon: Icons.first_page_rounded, label: 'Start', onTap: _ply > 0 ? () => _goTo(0) : null),
              DockButton(icon: Icons.chevron_left_rounded, label: 'Back', onTap: _ply > 0 ? () => _goTo(_ply - 1) : null),
              DockButton(
                icon: Icons.chevron_right_rounded,
                label: 'Next',
                onTap: _ply < _moves.length ? () => _goTo(_ply + 1) : null,
              ),
              DockButton(
                icon: Icons.last_page_rounded,
                label: 'End',
                onTap: _ply < _moves.length ? () => _goTo(_moves.length) : null,
              ),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 12),
            CoachBubble(note: note, busyWith: null, who: record.nameOf(review!.moverOf(_ply - 1))),
            if (!note.playedBest)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: GameButton(
                  style: GameButtonStyle.secondary,
                  height: 48,
                  onPressed: _toggleBest,
                  icon: _showBest ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  label: _showBest ? 'Back to the game move' : 'Show ${note.bestSan} on the board',
                ),
              ),
          ],
        ],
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
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ThinkingDots(color: AppColors.pass),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Coach is reviewing the game… $done / $total', style: AppText.title.copyWith(fontSize: 15)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 1 : done / total,
              minHeight: 8,
              color: AppColors.pass,
              backgroundColor: const Color(0xFF0E121B),
            ),
          ),
        ],
      ),
    );
  }
}

/// Both players' accuracy, then how many moves of each kind they played.
class _Summary extends StatelessWidget {
  const _Summary({required this.record, required this.review});

  final GameRecord record;
  final GameReview review;

  Widget _portrait(Side side) {
    final name = record.nameOf(side);
    final bot = bots.where((b) => b.name == name).firstOrNull;
    return bot != null ? BotAvatar(bot: bot, size: 40) : SidePortrait(side: side, size: 40);
  }

  @override
  Widget build(BuildContext context) {
    final white = review.counts(Side.white);
    final black = review.counts(Side.black);
    Widget player(Side side) => Expanded(
      child: Column(
        children: [
          _portrait(side),
          const SizedBox(height: 6),
          Text(
            record.nameOf(side),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.title.copyWith(fontSize: 13.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 2),
          Text('${review.accuracy(side).toStringAsFixed(1)}%', style: AppText.display(28, weight: FontWeight.w900)),
          Text('accuracy', style: AppText.eyebrow.copyWith(fontSize: 10, letterSpacing: 1.2)),
        ],
      ),
    );
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              player(Side.white),
              Column(
                children: [
                  Text(record.score, style: AppText.display(22, color: AppColors.gold)),
                  Text(record.reason.label, style: AppText.body.copyWith(fontSize: 11.5)),
                ],
              ),
              player(Side.black),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                for (final q in MoveQuality.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 30,
                          child: Text('${white[q]}', style: AppText.numbers(13.5, color: (white[q] ?? 0) > 0 ? q.color : AppColors.textFaint)),
                        ),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(q.icon, size: 14, color: q.color),
                              const SizedBox(width: 6),
                              Text(q.label, style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 30,
                          child: Text(
                            '${black[q]}',
                            textAlign: TextAlign.right,
                            style: AppText.numbers(13.5, color: (black[q] ?? 0) > 0 ? q.color : AppColors.textFaint),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
