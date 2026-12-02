import 'package:flutter/material.dart';

import '../../shared/models/enums.dart';
import 'app_colors.dart';

/// Atmospheric gradients that follow the current weather condition.
class WeatherGradients {
  const WeatherGradients._();

  static const Duration transition = Duration(milliseconds: 800);
  static const Curve curve = Curves.easeInOutCubic;

  static List<Color> palette(WeatherCondition condition, bool isNight) {
    if (isNight) {
      final clear =
          condition == WeatherCondition.nightClear ||
          condition == WeatherCondition.sunny ||
          condition == WeatherCondition.partlyCloudy;
      return clear
          ? const [Color(0xFF0B1026), Color(0xFF1B2A5A)]
          : const [Color(0xFF1A2238), Color(0xFF3A4663)];
    }
    return switch (condition) {
      WeatherCondition.sunny => const [
        Color(0xFF4FACFE),
        Color(0xFF00C6FB),
        Color(0xFFFFD27D),
      ],
      WeatherCondition.partlyCloudy => const [
        Color(0xFF6DA9E4),
        Color(0xFFA9C9EE),
      ],
      WeatherCondition.cloudy => const [Color(0xFF8E9EAB), Color(0xFFCBD5E1)],
      WeatherCondition.rain => const [Color(0xFF3A506B), Color(0xFF5C7A99)],
      WeatherCondition.heavyRain || WeatherCondition.thunderstorm => const [
        Color(0xFF1F2A44),
        Color(0xFF3B4A6B),
      ],
      WeatherCondition.nightClear => const [
        Color(0xFF0B1026),
        Color(0xFF1B2A5A),
      ],
      WeatherCondition.nightCloudy => const [
        Color(0xFF1A2238),
        Color(0xFF3A4663),
      ],
    };
  }

  static LinearGradient of(
    WeatherCondition condition, {
    bool isNight = false,
    Brightness brightness = Brightness.light,
  }) {
    final colors = palette(condition, isNight);
    final adjusted = brightness == Brightness.dark
        ? [for (final color in colors) Color.lerp(color, Colors.black, 0.2)!]
        : colors;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: adjusted,
    );
  }

  static LinearGradient hero(
    WeatherCondition condition, {
    bool isNight = false,
  }) {
    final colors = palette(condition, isNight);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors,
    );
  }

  static LinearGradient primaryButton(Brightness brightness) {
    return LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: brightness == Brightness.dark
          ? const [Color(0xFF60A5FA), Color(0xFF3B82F6)]
          : const [Color(0xFF3B82F6), Color(0xFF2563EB)],
    );
  }

  static LinearGradient sensorArea(Color accent) {
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [accent.withValues(alpha: 0.28), accent.withValues(alpha: 0)],
    );
  }

  static LinearGradient temperatureRange() {
    return const LinearGradient(colors: [Color(0xFF60A5FA), Color(0xFFFBBF24)]);
  }

  static LinearGradient insight({required Brightness brightness}) {
    final primary = AppColors.primary(brightness);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        primary.withValues(alpha: brightness == Brightness.dark ? 0.28 : 0.16),
        primary.withValues(alpha: brightness == Brightness.dark ? 0.12 : 0.06),
      ],
    );
  }
}
