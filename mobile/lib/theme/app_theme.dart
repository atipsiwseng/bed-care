import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';

abstract final class AppTheme {
  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: 'Prompt',
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.blue,
        brightness: Brightness.light,
        primary: AppColors.blue,
        onPrimary: Colors.white,
        error: AppColors.emergencyButton,
        onError: Colors.white,
        surface: AppColors.background,
        onSurface: AppColors.navy,
        onSurfaceVariant: AppColors.muted,
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.navy,
        displayColor: AppColors.navy,
        fontFamily: 'Prompt',
      ),
      splashColor: AppColors.blue.withValues(alpha: 0.08),
      highlightColor: AppColors.blue.withValues(alpha: 0.04),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(enableFeedback: false),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(enableFeedback: false),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(enableFeedback: false),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(enableFeedback: false),
      ),
    );
  }
}
