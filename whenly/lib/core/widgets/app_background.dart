import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The soft gradient with glowing shapes that sits behind every screen.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF0F1022), Color(0xFF17163A), Color(0xFF120F26)]
              : const [Color(0xFFF3F1FF), Color(0xFFECF1FF), Color(0xFFFBF3FF)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -90,
            right: -70,
            child: _Glow(
              size: 280,
              color: AppColors.violet.withValues(alpha: dark ? 0.30 : 0.22),
            ),
          ),
          Positioned(
            bottom: -120,
            left: -90,
            child: _Glow(
              size: 320,
              color: AppColors.indigo.withValues(alpha: dark ? 0.28 : 0.16),
            ),
          ),
          Positioned(
            top: 260,
            left: -60,
            child: _Glow(
              size: 180,
              color: AppColors.pink.withValues(alpha: dark ? 0.12 : 0.12),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

/// A [Scaffold] drawn over [AppBackground]. Every screen uses this so each
/// route paints its own full background (no see-through during transitions).
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.background = true,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  /// False for the tab screens, which sit on the home shell's background.
  final bool background;

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: appBar,
      body: body,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
    );
    return background ? AppBackground(child: scaffold) : scaffold;
  }
}
