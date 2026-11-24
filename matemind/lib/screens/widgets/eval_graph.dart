import 'dart:math';

import 'package:flutter/material.dart';

import '../../coach/coach.dart';
import '../../theme/app_theme.dart';

/// Who was better over the game: light area = White, dark = Black.
/// Tap or drag to jump to a move.
class EvalGraph extends StatelessWidget {
  const EvalGraph({
    super.key,
    required this.scores,
    required this.marks,
    required this.selected,
    required this.onSelect,
  });

  /// Score after each move from White's side, in pawns.
  final List<double> scores;
  final List<MoveQuality> marks;

  /// Index of the selected move, or -1 for the start.
  final int selected;
  final ValueChanged<int> onSelect;

  void _pick(Offset p, double width) {
    if (scores.isEmpty) return;
    final step = width / scores.length;
    onSelect((p.dx / step).floor().clamp(0, scores.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        onTapDown: (d) => _pick(d.localPosition, constraints.maxWidth),
        onHorizontalDragUpdate: (d) => _pick(d.localPosition, constraints.maxWidth),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: CustomPaint(
            size: Size(constraints.maxWidth, 84),
            painter: _GraphPainter(scores, marks, selected),
          ),
        ),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter(this.scores, this.marks, this.selected);

  final List<double> scores;
  final List<MoveQuality> marks;
  final int selected;

  /// Squashes pawns into −1 … +1 so small edges still show.
  static double _shape(double pawns) => 2 / (1 + exp(-0.45 * pawns)) - 1;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF2A303A));
    if (scores.isEmpty) return;
    final step = size.width / scores.length;
    double x(int i) => step * (i + 0.5);
    double y(double pawns) => size.height / 2 * (1 - _shape(pawns));

    final area = Path()..moveTo(0, size.height)..lineTo(0, y(0));
    for (var i = 0; i < scores.length; i++) {
      area.lineTo(x(i), y(scores[i]));
    }
    area
      ..lineTo(size.width, y(scores.last))
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = const Color(0xFFE9E4DA));

    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = AppColors.textMuted.withValues(alpha: 0.5)
        ..strokeWidth = 1,
    );

    for (var i = 0; i < marks.length && i < scores.length; i++) {
      final q = marks[i];
      if (q.index < MoveQuality.inaccuracy.index) continue;
      canvas.drawCircle(Offset(x(i), y(scores[i])), q == MoveQuality.inaccuracy ? 3 : 4,
          Paint()..color = q.color);
    }

    if (selected >= 0 && selected < scores.length) {
      canvas.drawLine(
        Offset(x(selected), 0),
        Offset(x(selected), size.height),
        Paint()
          ..color = AppColors.gold
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_GraphPainter old) =>
      old.selected != selected || old.scores != scores || old.marks != marks;
}
