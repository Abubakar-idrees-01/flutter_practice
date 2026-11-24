import 'package:flutter/material.dart';

/// MateMind's colours: a night tournament hall. Ink-blue room, ivory type,
/// one brass colour for the main action, and a colour per game mode.
abstract final class AppColors {
  // Room.
  static const ink = Color(0xFF0B0E16);
  static const inkTop = Color(0xFF151B2A);
  static const surface = Color(0xFF151A26);
  static const surfaceHigh = Color(0xFF1E2535);
  static const surfaceTop = Color(0xFF283044);
  static const outline = Color(0xFF283045);

  // Brass: the one colour for "do this".
  static const gold = Color(0xFFF2B544);
  static const goldSoft = Color(0xFFFFD98A);
  static const goldDeep = Color(0xFF9C6A1B);

  // Type.
  static const text = Color(0xFFF3EEE4);
  static const textMuted = Color(0xFF939CAD);
  static const textFaint = Color(0xFF5E677A);

  static const success = Color(0xFF4FD18B);
  static const danger = Color(0xFFFF5D57);

  // One colour per mode, used for tiles and their art.
  static const bots = Color(0xFF8E7BFF);
  static const online = Color(0xFF2FCFB4);
  static const train = Color(0xFFFF8A5C);
  static const pass = Color(0xFF5BB4FF);

  // Default "Walnut" board (flat colours behind the wood texture).
  static const boardLight = Color(0xFFE6CFA6);
  static const boardDark = Color(0xFF9C6B45);
}

/// Text font for everything you read.
const appFont = 'Manrope';

/// Display font for names, titles and big numbers.
const displayFont = 'Fraunces';

/// The type scale. Build text styles from here so screens stay consistent.
abstract final class AppText {
  static TextStyle display(double size, {Color color = AppColors.text, FontWeight weight = FontWeight.w800}) =>
      TextStyle(
        fontFamily: displayFont,
        fontSize: size,
        fontWeight: weight,
        height: 1.05,
        letterSpacing: -0.4,
        color: color,
      );

  static const title = TextStyle(
    fontFamily: appFont,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: AppColors.text,
    height: 1.2,
  );

  static const body = TextStyle(
    fontFamily: appFont,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
    height: 1.4,
  );

  /// Small capitals above a group: "PLAY AS", "CLOCK".
  static const eyebrow = TextStyle(
    fontFamily: appFont,
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.6,
    color: AppColors.textMuted,
  );

  /// Figures that change in place (clocks, ratings) keep their width.
  static TextStyle numbers(double size, {Color color = AppColors.text, FontWeight weight = FontWeight.w800}) =>
      TextStyle(
        fontFamily: appFont,
        fontSize: size,
        fontWeight: weight,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.gold,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.gold,
        onPrimary: AppColors.ink,
        secondary: AppColors.text,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.textMuted,
        surfaceContainerHighest: AppColors.surfaceHigh,
        outline: AppColors.outline,
        outlineVariant: AppColors.outline,
        error: AppColors.danger,
      );

  const roundedL = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));

  return ThemeData(
    useMaterial3: true,
    fontFamily: appFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.ink,
    splashFactory: InkSparkle.splashFactory,
    textTheme: const TextTheme(
      headlineSmall: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleLarge: TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleMedium: TextStyle(fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(fontWeight: FontWeight.w500),
      labelLarge: TextStyle(fontWeight: FontWeight.w800),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.outline),
      ),
      titleTextStyle: AppText.display(22),
      contentTextStyle: AppText.body.copyWith(fontSize: 15),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.surfaceTop,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.text,
      contentTextStyle: const TextStyle(fontFamily: appFont, color: AppColors.ink, fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.ink : AppColors.textMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.gold : AppColors.surface,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.gold : AppColors.outline,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: const TextStyle(color: AppColors.textFaint),
      labelStyle: const TextStyle(color: AppColors.textMuted),
      prefixIconColor: AppColors.textMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: roundedL,
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 15, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.outline),
        shape: roundedL,
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 15, fontWeight: FontWeight.w800),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.text,
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.gold),
    dividerTheme: const DividerThemeData(color: AppColors.outline, thickness: 1, space: 1),
  );
}
