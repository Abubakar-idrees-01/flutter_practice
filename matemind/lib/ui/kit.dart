// MateMind's own building blocks. Every screen is made from these so the
// whole app feels like one game: pressable buttons with a lip, panels lit
// from above, one header style and one selector style.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

// ---------------------------------------------------------------------------
// Room: background and screen frame
// ---------------------------------------------------------------------------

/// The room behind every screen: a soft light from above, a little film
/// grain, and an optional coloured glow for the mode you are in.
class GameBackdrop extends StatelessWidget {
  const GameBackdrop({super.key, required this.child, this.glow});

  final Widget child;

  /// A mode colour that tints the top of the room.
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final tint = glow;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.inkTop, AppColors.ink],
          stops: [0, 0.55],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (tint != null)
            Positioned(
              top: -220,
              left: -120,
              right: -120,
              height: 460,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [tint.withValues(alpha: 0.22), tint.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          const Positioned.fill(child: _Grain()),
          child,
        ],
      ),
    );
  }
}

class _Grain extends StatelessWidget {
  const _Grain();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: 0.05,
        child: Image.asset(
          'assets/art/grain.png',
          repeat: ImageRepeat.repeat,
          filterQuality: FilterQuality.none,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// A full screen: backdrop, the game header and a body.
class GameScaffold extends StatelessWidget {
  const GameScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.actions = const [],
    required this.body,
    this.glow,
    this.showBack = true,
    this.bottom,
  });

  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget body;
  final Color? glow;
  final bool showBack;

  /// Pinned under the body (e.g. the main button of the screen).
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: GameBackdrop(
        glow: glow,
        child: SafeArea(
          child: Column(
            children: [
              GameHeader(title: title, subtitle: subtitle, actions: actions, showBack: showBack),
              Expanded(child: body),
              ?bottom,
            ],
          ),
        ),
      ),
    );
  }
}

/// Back button, title (display font) and round action buttons.
class GameHeader extends StatelessWidget {
  const GameHeader({
    super.key,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
  });

  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && (ModalRoute.of(context)?.canPop ?? false);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            if (canPop)
              GameIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title case final title?)
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(22)),
                  if (subtitle case final subtitle?)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
            for (final a in actions) Padding(padding: const EdgeInsets.only(left: 8), child: a),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

/// Shrinks a little while pressed and gives a light tick, like a real key.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.scale = 0.97,
    this.haptic = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool haptic;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap == null || _down == v) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapCancel: () => _set(false),
        onTapUp: (_) => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.selectionClick();
                widget.onTap!();
              },
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

enum GameButtonStyle {
  /// Brass. One per screen: the thing you came to do.
  primary,

  /// Slate. Everything else.
  secondary,

  /// Red, for resigning and leaving.
  danger,

  /// Just a label, for "Not now", "View board".
  ghost,
}

/// A chunky button with a lip under it that sinks when pressed.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.style = GameButtonStyle.primary,
    this.height = 56,
    this.expand = true,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final GameButtonStyle style;
  final double height;
  final bool expand;

  /// Overrides the face colour of a primary button (e.g. a mode colour).
  final Color? color;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false;

  static const _lip = 4.0;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final (Color face, Color faceTop, Color lip, Color fg) = switch (widget.style) {
      GameButtonStyle.primary => () {
        final c = widget.color;
        if (c == null) return (AppColors.gold, AppColors.goldSoft, AppColors.goldDeep, const Color(0xFF231703));
        final hsl = HSLColor.fromColor(c);
        return (
          c,
          hsl.withLightness((hsl.lightness + 0.12).clamp(0, 1)).toColor(),
          hsl.withLightness((hsl.lightness - 0.25).clamp(0, 1)).toColor(),
          const Color(0xFF0B0E16),
        );
      }(),
      GameButtonStyle.secondary => (AppColors.surfaceTop, const Color(0xFF343D54), const Color(0xFF12161F), AppColors.text),
      GameButtonStyle.danger => (const Color(0xFFE5524C), const Color(0xFFFF7A70), const Color(0xFF8E2723), Colors.white),
      GameButtonStyle.ghost => (Colors.transparent, Colors.transparent, Colors.transparent, AppColors.text),
    };
    final ghost = widget.style == GameButtonStyle.ghost;
    final sink = _down && enabled && !ghost ? _lip : 0.0;
    final textSize = widget.height >= 52 ? 16.5 : 14.5;

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon case final icon?) ...[
          Icon(icon, size: textSize + 4, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: appFont,
              fontSize: textSize,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: fg,
            ),
          ),
        ),
      ],
    );

    // The face sits on a darker lip; pressing moves the face down onto it.
    Widget button = Padding(
      padding: EdgeInsets.only(top: ghost ? 0 : sink),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        padding: EdgeInsets.only(bottom: ghost ? 0 : _lip - sink),
        decoration: BoxDecoration(color: lip, borderRadius: BorderRadius.circular(16)),
        child: Container(
          height: widget.height,
          width: widget.expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: ghost
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [faceTop, face],
                    stops: const [0, 0.55],
                  ),
                ),
          child: Center(widthFactor: 1, child: content),
        ),
      ),
    );
    if (!widget.expand) button = IntrinsicWidth(child: button);

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: enabled ? () => setState(() => _down = false) : null,
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTap: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  widget.onPressed!();
                }
              : null,
          child: button,
        ),
      ),
    );
  }
}

/// A round button for headers and toolbars.
class GameIconButton extends StatelessWidget {
  const GameIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.active = false,
    this.size = 44,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;

  /// Lit in brass (e.g. the coach is on).
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: onPressed,
        scale: 0.92,
        semanticLabel: tooltip,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? AppColors.gold.withValues(alpha: 0.16) : AppColors.surfaceHigh,
            border: Border.all(
              color: active ? AppColors.gold.withValues(alpha: 0.6) : AppColors.outline,
            ),
          ),
          child: Icon(
            icon,
            size: size * 0.48,
            color: !enabled
                ? AppColors.textFaint
                : active
                ? AppColors.gold
                : AppColors.text,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Surfaces and labels
// ---------------------------------------------------------------------------

/// A raised slab lit from above: a bright top edge, a dark drop below.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = AppColors.surface,
    this.borderColor,
    this.radius = 20,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color? borderColor;
  final double radius;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? color : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? Colors.white.withValues(alpha: 0.06)),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.045), Colors.white.withValues(alpha: 0)],
          stops: const [0, 0.4],
        ),
      ),
      child: child,
    );
    if (onTap == null) return body;
    return Pressable(onTap: onTap, scale: 0.985, child: body);
  }
}

/// Small capitals above a group of controls.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.trailing, this.color});

  final String text;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: color == null ? AppText.eyebrow : AppText.eyebrow.copyWith(color: color),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A small tag: "MEDIUM", "+9", "LIVE".
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color = AppColors.textMuted, this.filled = false});

  final String text;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontFamily: appFont,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: filled ? AppColors.ink : color,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Selector
// ---------------------------------------------------------------------------

/// One choice out of a few, as a sunken track with a sliding raised thumb.
/// Wraps onto several rows when there are many options.
class PillSelector<T> extends StatelessWidget {
  const PillSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.label,
    this.perRow = 4,
  });

  final List<T> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T) label;
  final int perRow;

  @override
  Widget build(BuildContext context) {
    final rows = <List<T>>[
      for (var i = 0; i < options.length; i += perRow)
        options.sublist(i, (i + perRow).clamp(0, options.length)),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF0E121B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          for (final row in rows)
            Row(
              children: [
                for (final option in row)
                  Expanded(
                    child: _Pill(
                      text: label(option),
                      selected: option == value,
                      onTap: () => onChanged(option),
                    ),
                  ),
                // Keep pill widths equal on a short last row.
                for (var i = row.length; i < perRow && rows.length > 1; i++) const Spacer(),
              ],
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.selected, required this.onTap});

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      semanticLabel: text,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.surfaceTop : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? Colors.white.withValues(alpha: 0.08) : Colors.transparent),
          boxShadow: selected
              ? const [BoxShadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 2))]
              : null,
        ),
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(
            fontFamily: appFont,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: selected ? AppColors.text : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------

/// The frame every MateMind dialog uses.
class GameDialog extends StatelessWidget {
  const GameDialog({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(22, 24, 22, 18)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Asks a yes/no question. Returns true when [action] is chosen.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => GameDialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppText.display(24)),
          const SizedBox(height: 8),
          Text(message, style: AppText.body.copyWith(fontSize: 15)),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: GameButton(
                  label: 'Cancel',
                  style: GameButtonStyle.secondary,
                  height: 48,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GameButton(
                  label: action,
                  style: danger ? GameButtonStyle.danger : GameButtonStyle.primary,
                  height: 48,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return ok ?? false;
}

// ---------------------------------------------------------------------------
// Game dock
// ---------------------------------------------------------------------------

/// The row of game actions under the board.
class GameDock extends StatelessWidget {
  const GameDock({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Row(children: [for (final c in children) Expanded(child: c)]),
    );
  }
}

class DockButton extends StatelessWidget {
  const DockButton({super.key, required this.icon, required this.label, required this.onTap, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Lit in brass (e.g. a hint is showing).
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null
        ? AppColors.textFaint
        : active
        ? AppColors.gold
        : AppColors.text;
    return Pressable(
      onTap: onTap,
      scale: 0.9,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: appFont,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: color == AppColors.text ? AppColors.textMuted : color,
            ),
          ),
        ],
      ),
    );
  }
}

/// A coloured status line above a board: what is happening and what to do.
class StatusCard extends StatelessWidget {
  const StatusCard({super.key, required this.icon, required this.color, required this.title, this.detail});

  final IconData icon;
  final Color color;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [color.withValues(alpha: 0.16), AppColors.surface],
          stops: const [0, 0.6],
        ),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.18)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.title.copyWith(fontSize: 16.5, color: color == AppColors.textMuted ? AppColors.text : color)),
                if (detail case final detail?) ...[
                  const SizedBox(height: 2),
                  Text(detail, style: AppText.body.copyWith(fontSize: 13.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
