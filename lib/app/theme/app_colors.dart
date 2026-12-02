import 'package:flutter/material.dart';

import '../../shared/models/enums.dart';

/// Central colour tokens for the CuacaKu IoT design system.
///
/// Always resolve a colour through these helpers instead of hardcoding
/// values inside widgets, so light and dark mode stay in sync.
class AppColors {
  const AppColors._();

  static const Color seed = Color(0xFF3B82F6);

  // Light palette
  static const Color backgroundLight = Color(0xFFF4F7FB);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color primaryLight = Color(0xFF3B82F6);
  static const Color textPrimaryLight = Color(0xFF0F172A);
  static const Color textSecondaryLight = Color(0xFF64748B);

  // Dark palette
  static const Color backgroundDark = Color(0xFF0B1220);
  static const Color surfaceDark = Color(0xFF121A2B);
  static const Color primaryDark = Color(0xFF60A5FA);
  static const Color textPrimaryDark = Color(0xFFF1F5F9);
  static const Color textSecondaryDark = Color(0xFF94A3B8);

  // Semantic colours
  static const Color success = Color(0xFF22C55E);
  static const Color successDark = Color(0xFF4ADE80);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerDark = Color(0xFFF87171);

  // Sensor accents
  static const Color accentTemperature = Color(0xFFFF7A59);
  static const Color accentHumidity = Color(0xFF38BDF8);
  static const Color accentWind = Color(0xFF2DD4BF);
  static const Color accentPressure = Color(0xFFA78BFA);
  static const Color accentLight = Color(0xFFFBBF24);
  static const Color accentRain = Color(0xFF3B82F6);

  static bool _isDark(Brightness brightness) => brightness == Brightness.dark;

  static Color background(Brightness brightness) =>
      _isDark(brightness) ? backgroundDark : backgroundLight;

  static Color surface(Brightness brightness) =>
      _isDark(brightness) ? surfaceDark : surfaceLight;

  static Color primary(Brightness brightness) =>
      _isDark(brightness) ? primaryDark : primaryLight;

  static Color textPrimary(Brightness brightness) =>
      _isDark(brightness) ? textPrimaryDark : textPrimaryLight;

  static Color textSecondary(Brightness brightness) =>
      _isDark(brightness) ? textSecondaryDark : textSecondaryLight;

  static Color successOf(Brightness brightness) =>
      _isDark(brightness) ? successDark : success;

  static Color warningOf(Brightness brightness) =>
      _isDark(brightness) ? warningDark : warning;

  static Color dangerOf(Brightness brightness) =>
      _isDark(brightness) ? dangerDark : danger;

  /// Frosted surface fill used by glass components.
  static Color surfaceGlass(Brightness brightness) =>
      Colors.white.withValues(alpha: _isDark(brightness) ? 0.08 : 0.65);

  /// Slightly stronger glass fill for floating navigation and chips.
  static Color surfaceGlassStrong(Brightness brightness) =>
      Colors.white.withValues(alpha: _isDark(brightness) ? 0.14 : 0.82);

  static Color glassBorder(Brightness brightness) =>
      Colors.white.withValues(alpha: _isDark(brightness) ? 0.12 : 0.55);

  static Color get glassHighlight => Colors.white.withValues(alpha: 0.20);

  static Color sensorAccent(SensorParameter parameter) {
    return switch (parameter) {
      SensorParameter.temperature => accentTemperature,
      SensorParameter.humidity => accentHumidity,
      SensorParameter.wind => accentWind,
      SensorParameter.pressure => accentPressure,
      SensorParameter.light => accentLight,
      SensorParameter.rain => accentRain,
    };
  }

  static Color sensorAccentSoft(SensorParameter parameter) =>
      sensorAccent(parameter).withValues(alpha: 0.14);
}
