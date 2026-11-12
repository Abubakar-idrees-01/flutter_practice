import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A raised, rounded card with a soft 3D look. Sinks slightly when pressed.
class SoftCard extends StatefulWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.gradient,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Replaces the surface colour, for highlighted cards.
  final Gradient? gradient;

  @override
  State<SoftCard> createState() => _SoftCardState();
}

class _SoftCardState extends State<SoftCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(widget.radius);
    final highlighted = widget.gradient != null;

    final gradient =
        widget.gradient ??
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF26254B), Color(0xFF1A1933)]
              : const [Colors.white, Color(0xFFF7F5FF)],
        );

    final shadows = [
      BoxShadow(
        color: highlighted
            ? AppColors.indigo.withValues(alpha: 0.42)
            : dark
            ? Colors.black.withValues(alpha: 0.38)
            : AppColors.indigo.withValues(alpha: 0.13),
        blurRadius: _pressed ? 10 : 24,
        offset: Offset(0, _pressed ? 4 : 12),
      ),
      if (!dark && !highlighted)
        const BoxShadow(
          color: Colors.white,
          blurRadius: 10,
          offset: Offset(-4, -4),
        ),
    ];

    return AnimatedScale(
      scale: _pressed ? 0.975 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: gradient,
          boxShadow: shadows,
          border: Border.all(
            color: Colors.white.withValues(alpha: dark ? 0.07 : 0.9),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: widget.onTap == null
                ? null
                : (value) => setState(() => _pressed = value),
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    );
  }
}
