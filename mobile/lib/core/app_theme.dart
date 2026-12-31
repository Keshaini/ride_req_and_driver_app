import 'package:flutter/material.dart';

/// Sky-blue look for the whole app. Change the colours here only.
class AppColors {
  static const Color sky = Color(0xFFCFE8FF); // page background
  static const Color skyLight = Color(0xFFE8F4FF); // cards and highlights
  static const Color skyMid = Color(0xFFBBDEFB); // secondary highlights
  static const Color navy = Color(0xFF0B2E59); // text (strong contrast on sky)
  static const Color blue = Color(0xFF1565C0); // app bar and buttons
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.blue,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.blue,
    onPrimary: Colors.white,
    surface: AppColors.sky,
    onSurface: AppColors.navy,
    onSurfaceVariant: AppColors.navy,
    secondaryContainer: AppColors.skyMid,
    onSecondaryContainer: AppColors.navy,
    tertiaryContainer: AppColors.skyLight,
    onTertiaryContainer: AppColors.navy,
  );

  final base = ThemeData(colorScheme: scheme, useMaterial3: true);

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.sky,
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.navy,
      displayColor: AppColors.navy,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.blue,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: const CardThemeData(
      color: AppColors.skyLight,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(color: AppColors.navy),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.blue),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.blue),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.navy, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navy,
        side: const BorderSide(color: AppColors.blue),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.blue),
    ),
  );
}