import 'package:flutter/material.dart';

import '../board/piece_view.dart';
import '../game/chess_game.dart';
import '../settings/settings.dart';
import '../theme/app_theme.dart';

/// Board look, sounds, vibration and play options.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = SettingsScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Center(child: _BoardPreview(settings: s)),
            const SizedBox(height: 20),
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
                      color: s.boardTheme.dark,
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
                ListTile(
                  leading: const Icon(
                    Icons.favorite_outline_rounded,
                    color: AppColors.gold,
                  ),
                  title: const Text('Credits and licences'),
                  subtitle: const Text(
                    'Open-source parts that MateMind is built with',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'MateMind',
                    applicationVersion: '1.0.0',
                    applicationLegalese:
                        'Chess rules: chess package by David Kopec (MIT).\n'
                        'Pieces: chess_vectors_flutter (MIT), based on the Wikimedia '
                        'Commons chess pieces by Colin M.L. Burnett.\n'
                        'Puzzles: the Lichess puzzle database (lichess.org, CC0).\n'
                        'Sounds and engine: made for MateMind.',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: children),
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
    return SwitchListTile(
      secondary: Icon(icon, color: AppColors.gold),
      title: Text(title),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: AppColors.textMuted),
      ),
      value: value,
      onChanged: onChanged,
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
    return GestureDetector(
      onTap: onTap,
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
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var r = 0; r < 2; r++)
          Expanded(
            child: Row(
              children: [
                for (var c = 0; c < 2; c++)
                  Expanded(
                    child: ColoredBox(
                      color: (r + c).isEven ? theme.light : theme.dark,
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A small 4×2 slice of a board in the chosen colours.
class _BoardPreview extends StatelessWidget {
  const _BoardPreview({required this.settings});

  final AppSettings settings;

  static const _rows = [
    [
      (PieceKind.rook, Side.black),
      (PieceKind.queen, Side.black),
      (PieceKind.king, Side.black),
      (PieceKind.knight, Side.black),
    ],
    [
      (PieceKind.knight, Side.white),
      (PieceKind.bishop, Side.white),
      (PieceKind.queen, Side.white),
      (PieceKind.pawn, Side.white),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    const sq = 58.0;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < _rows.length; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var c = 0; c < _rows[r].length; c++)
                  Container(
                    width: sq,
                    height: sq,
                    color: (r + c).isEven
                        ? settings.boardTheme.light
                        : settings.boardTheme.dark,
                    child: pieceView(
                      _rows[r][c].$1,
                      _rows[r][c].$2,
                      sq,
                      settings.pieceStyle,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
