// Pictures drawn in code: large lit pieces for mode tiles and bot portraits.
import 'package:flutter/material.dart';

import '../board/piece_view.dart';
import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';

/// A big chess piece standing in coloured light, with a soft floor shadow.
class PieceArt extends StatelessWidget {
  const PieceArt({
    super.key,
    required this.kind,
    required this.size,
    this.side = Side.white,
    this.glow,
    this.style = PieceStyle.ivory,
  });

  final PieceKind kind;
  final double size;
  final Side side;
  final Color? glow;
  final PieceStyle style;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (glow case final glow?)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [glow.withValues(alpha: 0.55), glow.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          // Floor shadow.
          Positioned(
            bottom: size * 0.07,
            child: Container(
              width: size * 0.62,
              height: size * 0.1,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(Radius.elliptical(size * 0.31, size * 0.05)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.55), blurRadius: size * 0.08),
                ],
              ),
            ),
          ),
          // Light from the upper left gives the flat piece some volume.
          ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.25),
                Colors.transparent,
                Colors.black.withValues(alpha: side == Side.white ? 0.28 : 0.1),
              ],
              stops: const [0, 0.45, 1],
            ).createShader(rect),
            child: pieceView(kind, side, size, style),
          ),
        ],
      ),
    );
  }
}

/// A bot's portrait: their chess piece as a bust on the bot's own colours,
/// lit from the upper left.
class Portrait extends StatelessWidget {
  const Portrait({
    super.key,
    required this.piece,
    required this.colors,
    this.size = 44,
    this.ring,
  });

  final PieceKind piece;

  /// Light and deep colour of the background.
  final List<Color> colors;
  final double size;

  /// A coloured ring around the portrait (e.g. whose turn it is).
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.3);
    final ringColor = ring;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: size,
      height: size,
      padding: EdgeInsets.all(ringColor == null ? 0 : 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3 + 2),
        color: ringColor,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.6, -0.8),
              radius: 1.3,
              colors: [colors.first, colors.last, Color.lerp(colors.last, AppColors.ink, 0.55)!],
              stops: const [0, 0.55, 1],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                left: -size * 0.04,
                right: -size * 0.04,
                bottom: -size * 0.2,
                child: pieceView(piece, Side.white, size * 1.08, PieceStyle.ivory),
              ),
              // Top sheen.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white.withValues(alpha: 0.18), Colors.white.withValues(alpha: 0)],
                      stops: const [0, 0.35],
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
}

/// A player without a bot portrait: their king on a plain tile.
class SidePortrait extends StatelessWidget {
  const SidePortrait({super.key, required this.side, this.size = 44, this.ring, this.letter});

  final Side side;
  final double size;
  final Color? ring;

  /// Shows a letter (a username's first letter) instead of the king.
  final String? letter;

  @override
  Widget build(BuildContext context) {
    final light = side == Side.white;
    final colors = light
        ? const [Color(0xFFF6EBD6), Color(0xFFC9B693)]
        : const [Color(0xFF4A5168), Color(0xFF232838)];
    final ch = letter;
    if (ch != null) {
      return _LetterTile(letter: ch, colors: colors, size: size, ring: ring, dark: light);
    }
    return Portrait(
      piece: PieceKind.king,
      colors: colors,
      size: size,
      ring: ring,
    );
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile({required this.letter, required this.colors, required this.size, this.ring, required this.dark});

  final String letter;
  final List<Color> colors;
  final double size;
  final Color? ring;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: size,
      height: size,
      padding: EdgeInsets.all(ring == null ? 0 : 2),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * 0.3 + 2), color: ring),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.3),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        ),
        child: Text(
          letter.toUpperCase(),
          style: AppText.display(size * 0.48, color: dark ? AppColors.ink : AppColors.text, weight: FontWeight.w900),
        ),
      ),
    );
  }
}

/// A username's portrait: a letter on a colour picked from the name, so the
/// same friend always looks the same.
class UserPortrait extends StatelessWidget {
  const UserPortrait({super.key, required this.name, this.size = 44, this.ring});

  final String name;
  final double size;
  final Color? ring;

  static const _palettes = [
    [Color(0xFF8E7BFF), Color(0xFF4B3BB0)],
    [Color(0xFF2FCFB4), Color(0xFF13786A)],
    [Color(0xFFFF8A5C), Color(0xFFB2462A)],
    [Color(0xFF5BB4FF), Color(0xFF2560A8)],
    [Color(0xFFF2B544), Color(0xFF9C6A1B)],
    [Color(0xFFFF6F91), Color(0xFFA32C4C)],
  ];

  @override
  Widget build(BuildContext context) {
    final hash = name.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff);
    final colors = _palettes[hash % _palettes.length];
    return _LetterTile(
      letter: name.isEmpty ? '?' : name[0],
      colors: colors,
      size: size,
      ring: ring,
      dark: false,
    );
  }
}
