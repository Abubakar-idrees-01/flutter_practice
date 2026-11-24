import 'package:flutter/material.dart';

/// MateMind's colours: a calm, dark "night study" look with warm gold.
abstract final class AppColors {
  static const ink = Color(0xFF0F1217);
  static const surface = Color(0xFF181D24);
  static const surfaceHigh = Color(0xFF222933);
  static const outline = Color(0xFF2E3642);

  static const gold = Color(0xFFE8B04A);
  static const goldSoft = Color(0xFFF3D493);

  static const text = Color(0xFFF2EEE6);
  static const textMuted = Color(0xFF9AA3AE);

  static const success = Color(0xFF6CC58A);
  static const danger = Color(0xFFE5675C);

  // Default "Walnut" board.
  static const boardLight = Color(0xFFEBD7B7);
  static const boardDark = Color(0xFFB08562);
}

/// The app's font. Named everywhere a style is built by hand so text looks
/// the same on every phone (and in screenshots).
const appFont = 'Roboto';

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.gold,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.gold,
        onPrimary: AppColors.ink,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        error: AppColors.danger,
      );

  return ThemeData(
    useMaterial3: true,
    fontFamily: appFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.ink,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
      centerTitle: true,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
}
