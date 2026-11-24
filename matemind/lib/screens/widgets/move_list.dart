import 'package:flutter/material.dart';

import '../../coach/coach.dart';
import '../../game/chess_game.dart';
import '../../theme/app_theme.dart';

/// A one-line, sideways-scrolling list of moves: "1. e4 e5 2. Nf3 …".
/// Keeps the newest (or the [selected]) move in view.
class MoveList extends StatefulWidget {
  const MoveList({super.key, required this.moves, this.selected, this.onTap, this.marks});

  final List<PlayedMove> moves;

  /// Highlighted move (defaults to the newest; −1 for none).
  final int? selected;
  final ValueChanged<int>? onTap;

  /// Coach verdicts to show next to each move (game review).
  final List<MoveQuality?>? marks;

  @override
  State<MoveList> createState() => _MoveListState();
}

class _MoveListState extends State<MoveList> {
  final _scroll = ScrollController();
  final _selectedKey = GlobalKey();

  int get _highlighted => widget.selected ?? widget.moves.length - 1;

  @override
  void initState() {
    super.initState();
    _scheduleReveal(animate: false);
  }

  @override
  void didUpdateWidget(MoveList old) {
    super.didUpdateWidget(old);
    final oldHighlighted = old.selected ?? old.moves.length - 1;
    if (_highlighted != oldHighlighted || widget.moves.length != old.moves.length) {
      _scheduleReveal(animate: true);
    }
  }

  /// Scrolls so the highlighted move is visible (centred when possible).
  void _scheduleReveal({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.5,
        duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moves = widget.moves;
    return Container(
      height: 40,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0E121B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outline),
      ),
      child: moves.isEmpty
          ? Center(
              child: Text(
                'Make the first move',
                style: AppText.body.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            )
          : SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  for (var i = 0; i < moves.length; i++) ...[
                    if (i.isEven)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, right: 2),
                        child: Text(
                          '${i ~/ 2 + 1}.',
                          style: AppText.numbers(13, color: AppColors.textFaint, weight: FontWeight.w700),
                        ),
                      ),
                    _move(i),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _move(int i) {
    final highlighted = i == _highlighted;
    final marks = widget.marks;
    final mark = marks != null && i < marks.length ? marks[i] : null;
    return GestureDetector(
      key: highlighted ? _selectedKey : null,
      onTap: widget.onTap == null ? null : () => widget.onTap!(i),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: highlighted ? AppColors.surfaceTop : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text.rich(
          TextSpan(
            text: widget.moves[i].san,
            children: [
              if (mark != null && mark.symbol.isNotEmpty)
                TextSpan(text: mark.symbol, style: TextStyle(color: mark.color)),
            ],
          ),
          style: TextStyle(
            fontFamily: appFont,
            fontSize: 14.5,
            fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
            color: highlighted ? AppColors.goldSoft : AppColors.text.withValues(alpha: 0.85),
          ),
        ),
      ),
    );
  }
}
