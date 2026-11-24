import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../board/piece_view.dart';
import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../board/board_art.dart';
import '../board/chess_board.dart';
import '../theme/app_theme.dart';
import '../ui/kit.dart';

/// Board look, sounds, vibration and play options.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = SettingsScope.of(context);
    return GameScaffold(
      title: 'Settings',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        children: [
          const Center(child: _BoardPreview()),
          const SizedBox(height: 22),
          const _Heading('Board'),
          _ChoiceRow(
            children: [
              for (final theme in BoardTheme.values)
                _Choice(
                  label: theme.label,
                  selected: s.boardTheme == theme,
                  onTap: () => s.boardTheme = theme,
                  child: _Checker(theme: theme),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const _Heading('Pieces'),
          _ChoiceRow(
            children: [
              for (final style in PieceStyle.values)
                _Choice(
                  label: style.label,
                  selected: s.pieceStyle == style,
                  onTap: () => s.pieceStyle = style,
                  child: ColoredBox(
                    color: s.boardTheme.light,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        pieceView(PieceKind.knight, Side.white, 30, style),
                        pieceView(PieceKind.knight, Side.black, 30, style),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const _Heading('Play'),
          _Card(
            children: [
              _Toggle(
                icon: Icons.school_rounded,
                title: 'Coach tips',
                subtitle: 'Feedback on your moves in games on this phone',
                value: s.coachTips,
                onChanged: (v) => s.coachTips = v,
              ),
              _Toggle(
                icon: Icons.blur_circular_rounded,
                title: 'Show legal moves',
                subtitle: 'Dots on the squares a piece can go to',
                value: s.showLegalMoves,
                onChanged: (v) => s.showLegalMoves = v,
              ),
              _Toggle(
                icon: Icons.grid_on_rounded,
                title: 'Show coordinates',
                subtitle: 'Letters and numbers on the board edge',
                value: s.showCoordinates,
                onChanged: (v) => s.showCoordinates = v,
              ),
              _Toggle(
                icon: Icons.workspace_premium_rounded,
                title: 'Always promote to queen',
                subtitle: 'Skip the choice when a pawn reaches the end',
                value: s.autoQueen,
                onChanged: (v) => s.autoQueen = v,
              ),
              _Toggle(
                icon: Icons.screen_rotation_alt_rounded,
                title: 'Turn board in Pass & Play',
                subtitle: 'The player to move is always at the bottom',
                value: s.autoFlip,
                onChanged: (v) => s.autoFlip = v,
              ),
            ],
          ),
          const SizedBox(height: 20),
          const _Heading('Feel'),
          _Card(
            children: [
              _Toggle(
                icon: Icons.volume_up_rounded,
                title: 'Sounds',
                subtitle: 'Moves, captures, checks and results',
                value: s.sounds,
                onChanged: (v) => s.sounds = v,
              ),
              _Toggle(
                icon: Icons.vibration_rounded,
                title: 'Vibration',
                subtitle: 'A light tap on every move',
                value: s.haptics,
                onChanged: (v) => s.haptics = v,
              ),
              _Toggle(
                icon: Icons.animation_rounded,
                title: 'Animations',
                subtitle: 'Pieces slide to their squares',
                value: s.animations,
                onChanged: (v) => s.animations = v,
              ),
            ],
          ),
          const SizedBox(height: 20),
          const _Heading('About'),
          _Card(
            children: [
              _Row(
                icon: Icons.favorite_outline_rounded,
                title: 'Credits and licences',
                subtitle: 'Open-source parts that MateMind is built with',
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'MateMind',
                  applicationVersion: '1.0.0',
                  applicationLegalese:
                      'Chess rules: chess package by David Kopec (MIT).\n'
                      'Pieces: chess_vectors_flutter (MIT), based on the Wikimedia '
                      'Commons chess pieces by Colin M.L. Burnett.\n'
                      'Puzzles: the Lichess puzzle database (lichess.org, CC0).\n'
                      'Fonts: Fraunces and Manrope (SIL Open Font License).\n'
                      'Sounds, art, textures and engine: made for MateMind.',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Eyebrow(text);
}

/// A panel of rows with thin lines between them.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 52, height: 1),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Icon(icon, color: AppColors.textMuted, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.title.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppText.body.copyWith(fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _Row(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: () => onChanged(!value),
      trailing: Switch(value: value, onChanged: onChanged),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 98,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.94,
      semanticLabel: label,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 72,
            height: 64,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppColors.gold : AppColors.outline,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: child,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: appFont,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? AppColors.text : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Checker extends StatelessWidget {
  const _Checker({required this.theme});

  final BoardTheme theme;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _CheckerPainter(theme, BoardArt.textures(theme.texture)),
    child: const SizedBox.expand(),
  );
}

/// Four squares of a board theme, textured when it has a texture.
class _CheckerPainter extends CustomPainter {
  _CheckerPainter(this.theme, this.textures);

  final BoardTheme theme;
  final (ui.Image, ui.Image)? textures;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / 2;
    final h = size.height / 2;
    for (var r = 0; r < 2; r++) {
      for (var c = 0; c < 2; c++) {
        final light = (r + c).isEven;
        final rect = Rect.fromLTWH(c * w, r * h, w, h);
        canvas.drawRect(rect, Paint()..color = light ? theme.light : theme.dark);
        if (textures case (final l, final d)) {
          final image = light ? l : d;
          final cut = image.width / 4.0;
          final offset = (r * 2 + c) * cut * 0.7;
          canvas.drawImageRect(image, Rect.fromLTWH(offset, offset, cut, cut * h / w), rect, Paint());
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerPainter old) => old.theme != theme || old.textures != textures;
}

/// A real board in the chosen look, with a game in progress.
class _BoardPreview extends StatefulWidget {
  const _BoardPreview();

  @override
  State<_BoardPreview> createState() => _BoardPreviewState();
}

class _BoardPreviewState extends State<_BoardPreview> {
  final _game = ChessGame();

  @override
  void initState() {
    super.initState();
    for (final m in [
      'e2e4',
      'e7e5',
      'g1f3',
      'b8c6',
      'f1c4',
      'g8f6',
      'd2d3',
      'f8c5',
    ]) {
      _game.playUci(m);
    }
  }

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 232,
      child: ChessBoard(game: _game, interactive: false, animate: false),
    );
  }
}
