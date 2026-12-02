import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Typography scale for the app.
///
/// Numbers that change often (temperature, wind, stats) use tabular figures so
/// digits do not shift while animating.
class AppTypography {
  const AppTypography._();

  static const FontFeature tabularFigure = FontFeature('tnum');
  static const List<FontFeature> tabular = [tabularFigure];

  static TextTheme textTheme(Brightness brightness) {
    final primary = AppColors.textPrimary(brightness);
    final secondary = AppColors.textSecondary(brightness);

    final theme = const TextTheme(
      displayLarge: TextStyle(
        fontSize: 84,
        fontWeight: FontWeight.w200,
        height: 0.95,
        letterSpacing: -2.5,
        fontFeatures: tabular,
      ),
      displayMedium: TextStyle(
        fontSize: 56,
        fontWeight: FontWeight.w300,
        height: 1,
        letterSpacing: -1.5,
        fontFeatures: tabular,
      ),
      displaySmall: TextStyle(
        fontSize: 40,
        fontWeight: FontWeight.w300,
        height: 1.05,
        letterSpacing: -1,
        fontFeatures: tabular,
      ),
      headlineLarge: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.15,
        letterSpacing: -0.5,
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.3,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      titleMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      titleSmall: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
      ),
      bodyMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.2,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.2,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.2,
        letterSpacing: 0.2,
      ),
    );

    return theme
        .apply(bodyColor: primary, displayColor: primary)
        .copyWith(
          bodySmall: theme.bodySmall?.copyWith(color: secondary),
          labelMedium: theme.labelMedium?.copyWith(color: secondary),
          labelSmall: theme.labelSmall?.copyWith(color: secondary),
        );
  }
}
