import 'package:flutter/material.dart';

/// SkinSight colours: calm deep teal on a soft off-white.
class AppColors {
  static const teal = Color(0xFF0E5E6F);
  static const tealSoft = Color(0xFFE1EFF1);
  static const paper = Color(0xFFF5F6F4);
  static const card = Colors.white;
  static const ink = Color(0xFF172126);
  static const inkSoft = Color(0xFF5A666B);
  static const line = Color(0xFFE1E5E3);
  static const amber = Color(0xFFB57A00);
  static const amberSoft = Color(0xFFFFF3D6);
  static const red = Color(0xFFC0392B);
  static const redSoft = Color(0xFFFDECEA);
}

/// Same colour per class as the charts in the eval report.
class ClassStyle {
  const ClassStyle(this.color, this.icon);
  final Color color;
  final IconData icon;

  static ClassStyle of(String label) => switch (label) {
        'Chickenpox' => const ClassStyle(Color(0xFF257DE0), Icons.bubble_chart_outlined),
        'Measles' => const ClassStyle(Color(0xFFE0621F), Icons.grain),
        'Monkeypox' => const ClassStyle(Color(0xFF00A383), Icons.blur_circular),
        'Normal' => const ClassStyle(Color(0xFFC78A00), Icons.spa_outlined),
        _ => const ClassStyle(AppColors.inkSoft, Icons.help_outline),
      };
}

const appFont = 'Roboto';

/// Urdu names (e.g. خسرہ) are not in Roboto. Android ships this font for
/// Arabic script, and naming it keeps the screenshots right as well.
const appFontFallback = ['Noto Naskh Arabic'];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.teal,
    primary: AppColors.teal,
    surface: AppColors.paper,
  );
  final base = ThemeData(
      useMaterial3: true, colorScheme: scheme, fontFamily: appFont, fontFamilyFallback: appFontFallback);
  final text = base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.paper,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.ink,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: appFont, fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.4),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        foregroundColor: AppColors.teal,
        side: const BorderSide(color: AppColors.teal, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.tealSoft,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: appFont, fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
