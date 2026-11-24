import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../settings/settings.dart';
import 'piece_view.dart';

/// A small picture of a position, for cards and lists. Not interactive.
class MiniBoard extends StatelessWidget {
  const MiniBoard({super.key, required this.game, this.size = 72, this.flipped = false});

  /// A position made by playing [moves] from the start.
  factory MiniBoard.afterMoves(List<String> moves, {Key? key, double size = 72, bool flipped = false}) {
    final g = ChessGame();
    for (final m in moves) {
      g.playUci(m);
    }
    return MiniBoard(key: key, game: g, size: size, flipped: flipped);
  }

  final ChessGame game;
  final double size;
  final bool flipped;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final theme = settings.boardTheme;
    final sq = size / 8;
    final pieces = <Widget>[];
    for (var rank = 1; rank <= 8; rank++) {
      for (var file = 0; file < 8; file++) {
        final square = '${ChessGame.files[file]}$rank';
        final piece = game.pieceAt(square);
        if (piece == null) continue;
        final col = flipped ? 7 - file : file;
        final row = flipped ? rank - 1 : 8 - rank;
        pieces.add(
          Positioned(
            left: col * sq,
            top: row * sq,
            width: sq,
            height: sq,
            child: pieceView(piece.kind, piece.side, sq, settings.pieceStyle),
          ),
        );
      }
    }
    return Container(
      width: size + 6,
      height: size + 6,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        color: const Color(0xFF0D1018),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _Squares(theme.light, theme.dark))),
            ...pieces,
          ],
        ),
      ),
    );
  }
}

class _Squares extends CustomPainter {
  _Squares(this.light, this.dark);

  final Color light;
  final Color dark;

  @override
  void paint(Canvas canvas, Size size) {
    final sq = size.width / 8;
    canvas.drawRect(Offset.zero & size, Paint()..color = light);
    final paint = Paint()..color = dark;
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        if ((r + c).isOdd) canvas.drawRect(Rect.fromLTWH(c * sq, r * sq, sq, sq), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Squares old) => old.light != light || old.dark != dark;
}
