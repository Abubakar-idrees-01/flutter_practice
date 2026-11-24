import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'board_art.dart';
import 'piece_view.dart';
import 'promotion_picker.dart';

/// An interactive chess board.
///
/// Move by tapping a piece then a square, or by dragging. Shows legal-move
/// dots, the last move, the selected piece and a red glow on a checked king.
class ChessBoard extends StatefulWidget {
  const ChessBoard({
    super.key,
    required this.game,
    this.flipped = false,
    this.playableSide,
    this.onMoved,
    this.hint,
    this.animate = true,
    this.interactive = true,
  });

  final ChessGame game;

  /// Show the board from Black's side.
  final bool flipped;

  /// Only this side may be moved by touch. Null means whoever's turn it is
  /// (Pass & Play).
  final Side? playableSide;

  /// Called after the player makes a move.
  final VoidCallback? onMoved;

  /// A suggested move to draw as an arrow, e.g. ("g1", "f3").
  final (String, String)? hint;

  /// Slide pieces to their new squares instead of jumping.
  final bool animate;

  /// False for a board you only look at (game review).
  final bool interactive;

  @override
  State<ChessBoard> createState() => _ChessBoardState();
}

class _ChessBoardState extends State<ChessBoard>
    with SingleTickerProviderStateMixin {
  String? _selected;
  String? _dragFrom;
  Offset? _dragPosition;
  double _squareSize = 0;

  // Slide animation. After every change of the position we compare the old
  // and new boards: pieces that moved slide from their old square, and
  // captured pieces fade out. This covers castling, en passant, promotion
  // and undo without special cases.
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  late Map<String, BoardPiece> _snapshot = _takeSnapshot();
  Map<String, String> _slideFrom = const {}; // destination -> origin
  Map<String, BoardPiece> _fading = const {};
  String? _droppedOn; // a dragged piece is already where it belongs

  ChessGame get _game => widget.game;
  late AppSettings _settings;

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settings = SettingsScope.of(context);
  }

  @override
  void didUpdateWidget(ChessBoard old) {
    super.didUpdateWidget(old);
    if (old.game != widget.game) {
      old.game.removeListener(_onGameChanged);
      widget.game.addListener(_onGameChanged);
      _snapshot = _takeSnapshot();
      _slide.value = 1;
    }
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _slide.dispose();
    super.dispose();
  }

  Map<String, BoardPiece> _takeSnapshot() => {
    for (final square in _allSquares) square: ?_game.pieceAt(square),
  };

  void _onGameChanged() {
    final next = _takeSnapshot();
    final (slides, fades) = diffBoards(_snapshot, next);
    _snapshot = next;
    final dropped = _droppedOn;
    _droppedOn = null;
    if (dropped != null) {
      slides.remove(dropped);
      fades.remove(dropped);
    }
    if (!widget.animate ||
        !_settings.animations ||
        (slides.isEmpty && fades.isEmpty)) {
      _slideFrom = const {};
      _fading = const {};
      _slide.value = 1;
      return;
    }
    _slideFrom = slides;
    _fading = fades;
    _slide.forward(from: 0);
  }

  bool _canMove(String square) {
    final piece = _game.pieceAt(square);
    if (piece == null || _game.isOver || piece.side != _game.turn) return false;
    return widget.playableSide == null || widget.playableSide == piece.side;
  }

  String? _squareAt(Offset p) {
    final col = (p.dx / _squareSize).floor();
    final row = (p.dy / _squareSize).floor();
    if (col < 0 || col > 7 || row < 0 || row > 7) return null;
    final file = widget.flipped ? 7 - col : col;
    final rank = widget.flipped ? row + 1 : 8 - row;
    return '${ChessGame.files[file]}$rank';
  }

  Offset _topLeftOf(String square) {
    final file = ChessGame.files.indexOf(square[0]);
    final rank = int.parse(square[1]);
    final col = widget.flipped ? 7 - file : file;
    final row = widget.flipped ? rank - 1 : 8 - rank;
    return Offset(col * _squareSize, row * _squareSize);
  }

  Future<void> _tryMove(String from, String to) async {
    final settings = _settings;
    PieceKind? promotion;
    if (_game.isPromotion(from, to) && !settings.autoQueen) {
      promotion = await showPromotionPicker(context, _game.turn);
      if (promotion == null || !mounted) return;
    }
    if (_game.move(from, to, promotion: promotion)) {
      setState(() => _selected = null);
      widget.onMoved?.call();
    }
  }

  void _onTapUp(TapUpDetails details) {
    final square = _squareAt(details.localPosition);
    if (square == null) return;
    final selected = _selected;
    if (selected != null && _game.legalTargets(selected).contains(square)) {
      _tryMove(selected, square);
    } else if (square != selected && _canMove(square)) {
      setState(() => _selected = square);
    } else {
      setState(() => _selected = null);
    }
  }

  void _onPanStart(DragStartDetails details) {
    final square = _squareAt(details.localPosition);
    if (square == null || !_canMove(square)) return;
    setState(() {
      _selected = square;
      _dragFrom = square;
      _dragPosition = details.localPosition;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_dragFrom == null) return;
    setState(() => _dragPosition = details.localPosition);
  }

  void _onPanEnd([DragEndDetails? _]) {
    final from = _dragFrom;
    final target = _dragPosition == null ? null : _squareAt(_dragPosition!);
    setState(() {
      _dragFrom = null;
      _dragPosition = null;
    });
    if (from != null &&
        target != null &&
        _game.legalTargets(from).contains(target)) {
      if (!_game.isPromotion(from, target) || _settings.autoQueen) {
        _droppedOn = target;
      }
      _tryMove(from, target);
    }
  }

  @override
  Widget build(BuildContext context) {
    // A dark lacquered frame with a thin bright bevel, lifted off the table.
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2E3548), Color(0xFF0D1018)],
          ),
          boxShadow: const [
            BoxShadow(color: Color(0x99000000), blurRadius: 28, offset: Offset(0, 14)),
            BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _squareSize = constraints.maxWidth / 8;
            return ListenableBuilder(
              listenable: _game,
              builder: (context, _) => _buildBoard(),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBoard() {
    // Drop a selection the game no longer allows (e.g. after an undo).
    if (_selected != null && !_canMove(_selected!)) _selected = null;
    final selected = _selected;
    final targets = selected == null || !_settings.showLegalMoves
        ? const <String>{}
        : _game.legalTargets(selected);
    final hover = _dragPosition == null ? null : _squareAt(_dragPosition!);
    final size = _squareSize;

    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: IgnorePointer(
        ignoring: !widget.interactive,
        child: GestureDetector(
          onTapUp: _onTapUp,
          onPanStart: _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd: _onPanEnd,
          onPanCancel: _onPanEnd,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _BoardPainter(
                    theme: _settings.boardTheme,
                    textures: BoardArt.textures(_settings.boardTheme.texture),
                    showCoordinates: _settings.showCoordinates,
                    flipped: widget.flipped,
                    lastMove: _game.lastMove,
                    selected: selected,
                    targets: targets,
                    occupied: {
                      for (final t in targets)
                        if (_game.pieceAt(t) != null) t,
                    },
                    checkSquare: _game.checkedKingSquare,
                    hover: targets.contains(hover) ? hover : null,
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _slide,
                    builder: (context, _) => _buildPieces(size),
                  ),
                ),
              ),
              if (_dragFrom != null && _dragPosition != null)
                if (_game.pieceAt(_dragFrom!) case final piece?)
                  Positioned(
                    // Lift the piece a little above the finger so it stays visible.
                    left: _dragPosition!.dx - size * 0.6,
                    top: _dragPosition!.dy - size * 0.95,
                    width: size * 1.2,
                    height: size * 1.2,
                    child: IgnorePointer(
                      child: _ShadowedPiece(
                        piece: piece,
                        size: size * 1.2,
                        style: _settings.pieceStyle,
                        lifted: true,
                      ),
                    ),
                  ),
              if (widget.hint case (final from, final to))
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _ArrowPainter(
                        from: _topLeftOf(from) + Offset(size / 2, size / 2),
                        to: _topLeftOf(to) + Offset(size / 2, size / 2),
                        squareSize: size,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPieces(double size) {
    final animating = _slide.isAnimating;
    final t = Curves.easeOutCubic.transform(_slide.value);
    final still = <Widget>[];
    final moving = <Widget>[];

    if (animating) {
      _fading.forEach((square, piece) {
        final at = _topLeftOf(square);
        still.add(
          Positioned(
            left: at.dx,
            top: at.dy,
            width: size,
            height: size,
            child: Opacity(
              opacity: 1 - t,
              child: _ShadowedPiece(piece: piece, size: size, style: _settings.pieceStyle),
            ),
          ),
        );
      });
    }

    for (final square in _allSquares) {
      if (square == _dragFrom) continue;
      final piece = _game.pieceAt(square);
      if (piece == null) continue;
      final origin = animating ? _slideFrom[square] : null;
      final at = origin == null
          ? _topLeftOf(square)
          : Offset.lerp(_topLeftOf(origin), _topLeftOf(square), t)!;
      (origin == null ? still : moving).add(
        Positioned(
          left: at.dx,
          top: at.dy,
          width: size,
          height: size,
          child: _ShadowedPiece(piece: piece, size: size, style: _settings.pieceStyle),
        ),
      );
    }
    // Moving pieces are drawn last so they pass over the others.
    return Stack(children: [...still, ...moving]);
  }

  static final _allSquares = [
    for (var rank = 1; rank <= 8; rank++)
      for (final file in ChessGame.files.split('')) '$file$rank',
  ];
}

/// A piece with a soft contact shadow, so it stands on the board.
class _ShadowedPiece extends StatelessWidget {
  const _ShadowedPiece({required this.piece, required this.size, required this.style, this.lifted = false});

  final BoardPiece piece;
  final double size;
  final PieceStyle style;

  /// Being dragged: the shadow falls further and softer.
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: size * 0.22,
          right: size * 0.22,
          bottom: lifted ? -size * 0.12 : size * 0.07,
          height: size * 0.1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.elliptical(size * 0.3, size * 0.05)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: lifted ? 0.35 : 0.42),
                  blurRadius: size * (lifted ? 0.14 : 0.06),
                ),
              ],
            ),
          ),
        ),
        pieceView(piece.kind, piece.side, size, style),
      ],
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.theme,
    required this.textures,
    required this.showCoordinates,
    required this.flipped,
    required this.lastMove,
    required this.selected,
    required this.targets,
    required this.occupied,
    required this.checkSquare,
    required this.hover,
  });

  final BoardTheme theme;
  final (ui.Image, ui.Image)? textures;
  final bool showCoordinates;
  final bool flipped;
  final PlayedMove? lastMove;
  final String? selected;
  final Set<String> targets;
  final Set<String> occupied;
  final String? checkSquare;
  final String? hover;

  static const _lastMoveTint = Color(0x66FFD45C);
  static const _selectedTint = Color(0x8CFFD45C);
  static const _hint = Color(0x33000000);

  @override
  void paint(Canvas canvas, Size size) {
    final sq = size.width / 8;
    Rect rectOf(String square) {
      final file = ChessGame.files.indexOf(square[0]);
      final rank = int.parse(square[1]);
      final col = flipped ? 7 - file : file;
      final row = flipped ? rank - 1 : 8 - rank;
      return Rect.fromLTWH(col * sq, row * sq, sq, sq);
    }

    // Squares and coordinates.
    for (var row = 0; row < 8; row++) {
      for (var col = 0; col < 8; col++) {
        final light = (row + col).isEven;
        final rect = Rect.fromLTWH(col * sq, row * sq, sq, sq);
        canvas.drawRect(
          rect,
          Paint()..color = light ? theme.light : theme.dark,
        );
        if (textures case (final lightImage, final darkImage)) {
          // Each square shows its own cut of the material, turned so the
          // grain runs along the board.
          final image = light ? lightImage : darkImage;
          final cut = image.width / 4.5;
          final seed = row * 8 + col;
          final sx = ((seed * 97 + 31) % 61) / 61 * (image.width - cut);
          final sy = ((seed * 53 + 17) % 67) / 67 * (image.height - cut);
          canvas.drawImageRect(
            image,
            Rect.fromLTWH(sx, sy, cut, cut),
            rect,
            Paint()..filterQuality = FilterQuality.medium,
          );
        }

        if (!showCoordinates) continue;
        final labelColor = light ? theme.dark : theme.light;
        if (col == 0) {
          final rank = flipped ? row + 1 : 8 - row;
          _label(
            canvas,
            '$rank',
            rect.topLeft + Offset(sq * 0.06, sq * 0.03),
            labelColor,
            sq,
          );
        }
        if (row == 7) {
          final file = ChessGame.files[flipped ? 7 - col : col];
          final painter = _textPainter(file, labelColor, sq);
          painter.paint(
            canvas,
            rect.bottomRight -
                Offset(painter.width + sq * 0.07, painter.height + sq * 0.02),
          );
        }
      }
    }

    // A soft falloff towards the frame, as if lit from above.
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = RadialGradient(
          radius: 0.75,
          colors: [Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: 0.16)],
          stops: const [0.6, 1],
        ).createShader(all),
    );

    // Highlights.
    final last = lastMove;
    if (last != null) {
      canvas.drawRect(rectOf(last.from), Paint()..color = _lastMoveTint);
      canvas.drawRect(rectOf(last.to), Paint()..color = _lastMoveTint);
    }
    if (selected != null) {
      canvas.drawRect(rectOf(selected!), Paint()..color = _selectedTint);
    }
    if (checkSquare != null) {
      final rect = rectOf(checkSquare!);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFFF3B30), Color(0xAAE5675C), Color(0x00E5675C)],
            stops: [0, 0.45, 1],
          ).createShader(rect),
      );
    }
    if (hover != null) {
      canvas.drawRect(rectOf(hover!), Paint()..color = const Color(0x40FFFFFF));
    }

    // Legal-move hints: dots for empty squares, rings for captures.
    for (final t in targets) {
      final rect = rectOf(t);
      if (occupied.contains(t)) {
        canvas.drawCircle(
          rect.center,
          sq * 0.44,
          Paint()
            ..color = _hint
            ..style = PaintingStyle.stroke
            ..strokeWidth = sq * 0.09,
        );
      } else {
        canvas.drawCircle(rect.center, sq * 0.15, Paint()..color = _hint);
      }
    }
  }

  void _label(Canvas canvas, String text, Offset at, Color color, double sq) {
    _textPainter(text, color, sq).paint(canvas, at);
  }

  TextPainter _textPainter(String text, Color color, double sq) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: appFont,
          color: color,
          fontSize: sq * 0.19,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}

/// A thick translucent arrow between two square centres.
class _ArrowPainter extends CustomPainter {
  _ArrowPainter({
    required this.from,
    required this.to,
    required this.squareSize,
  });

  final Offset from;
  final Offset to;
  final double squareSize;

  static const _color = Color(0xD94FD18B);

  @override
  void paint(Canvas canvas, Size size) {
    final delta = to - from;
    final length = delta.distance;
    if (length == 0) return;
    final dir = delta / length;
    final normal = Offset(-dir.dy, dir.dx);
    final shaft = squareSize * 0.09;
    final headLength = squareSize * 0.42;
    final headWidth = squareSize * 0.3;

    final start = from + dir * (squareSize * 0.18);
    final headBase = to - dir * headLength;
    final path = Path()
      ..moveTo((start + normal * shaft).dx, (start + normal * shaft).dy)
      ..lineTo((headBase + normal * shaft).dx, (headBase + normal * shaft).dy)
      ..lineTo(
        (headBase + normal * headWidth).dx,
        (headBase + normal * headWidth).dy,
      )
      ..lineTo(to.dx, to.dy)
      ..lineTo(
        (headBase - normal * headWidth).dx,
        (headBase - normal * headWidth).dy,
      )
      ..lineTo((headBase - normal * shaft).dx, (headBase - normal * shaft).dy)
      ..lineTo((start - normal * shaft).dx, (start - normal * shaft).dy)
      ..close();
    canvas.drawPath(path, Paint()..color = _color);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) =>
      old.from != from || old.to != to || old.squareSize != squareSize;
}

/// Compares two boards and works out which pieces slid where
/// (destination -> origin) and which were captured.
@visibleForTesting
(Map<String, String>, Map<String, BoardPiece>) diffBoards(
  Map<String, BoardPiece> before,
  Map<String, BoardPiece> after,
) {
  bool same(BoardPiece? a, BoardPiece? b) =>
      a?.kind == b?.kind && a?.side == b?.side;
  final removed = <String, BoardPiece>{};
  final added = <String, BoardPiece>{};
  for (final square in _ChessBoardState._allSquares) {
    final a = before[square];
    final b = after[square];
    if (same(a, b)) continue;
    if (a != null) removed[square] = a;
    if (b != null) added[square] = b;
  }
  // A new game or a big jump: just show the new position.
  if (removed.length + added.length > 6) return ({}, {});

  final slides = <String, String>{};
  final unused = Map.of(removed);
  String? take(bool Function(BoardPiece) test) {
    for (final entry in unused.entries) {
      if (test(entry.value)) {
        unused.remove(entry.key);
        return entry.key;
      }
    }
    return null;
  }

  // Exact piece matches first, then a same-colour piece (promotion).
  final leftover = <String, BoardPiece>{};
  added.forEach((square, piece) {
    final origin = take((p) => same(p, piece));
    if (origin != null) {
      slides[square] = origin;
    } else {
      leftover[square] = piece;
    }
  });
  leftover.forEach((square, piece) {
    final origin = take((p) => p.side == piece.side);
    if (origin != null) slides[square] = origin;
  });
  return (slides, unused);
}
