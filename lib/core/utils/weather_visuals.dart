import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_gradients.dart';
import '../../shared/models/enums.dart';

IconData weatherIcon(WeatherCondition condition) {
  return switch (condition) {
    WeatherCondition.sunny => Icons.wb_sunny_rounded,
    WeatherCondition.partlyCloudy => Icons.wb_cloudy_rounded,
    WeatherCondition.cloudy => Icons.cloud_rounded,
    WeatherCondition.rain => Icons.umbrella_rounded,
    WeatherCondition.heavyRain => Icons.water_drop_rounded,
    WeatherCondition.thunderstorm => Icons.thunderstorm_rounded,
    WeatherCondition.nightClear => Icons.nightlight_round,
    WeatherCondition.nightCloudy => Icons.nights_stay_rounded,
  };
}

IconData weatherIconSmall(WeatherCondition condition) {
  return switch (condition) {
    WeatherCondition.sunny => Icons.wb_sunny_outlined,
    WeatherCondition.partlyCloudy => Icons.wb_cloudy_outlined,
    WeatherCondition.cloudy => Icons.cloud_outlined,
    WeatherCondition.rain => Icons.umbrella_outlined,
    WeatherCondition.heavyRain => Icons.water_drop_outlined,
    WeatherCondition.thunderstorm => Icons.thunderstorm_outlined,
    WeatherCondition.nightClear => Icons.nightlight_outlined,
    WeatherCondition.nightCloudy => Icons.nights_stay_outlined,
  };
}

List<Color> conditionGradient(WeatherCondition condition) {
  return WeatherGradients.palette(condition, condition.isNight);
}

Color conditionAccent(WeatherCondition condition) {
  return switch (condition) {
    WeatherCondition.sunny => AppColors.accentLight,
    WeatherCondition.partlyCloudy => const Color(0xFF6DA9E4),
    WeatherCondition.cloudy => const Color(0xFF8E9EAB),
    WeatherCondition.rain => AppColors.accentHumidity,
    WeatherCondition.heavyRain => AppColors.accentRain,
    WeatherCondition.thunderstorm => AppColors.accentPressure,
    WeatherCondition.nightClear => const Color(0xFF60A5FA),
    WeatherCondition.nightCloudy => const Color(0xFF94A3B8),
  };
}

Color parameterColor(SensorParameter parameter) {
  return AppColors.sensorAccent(parameter);
}

IconData parameterIcon(SensorParameter parameter) {
  return switch (parameter) {
    SensorParameter.temperature => Icons.thermostat_rounded,
    SensorParameter.humidity => Icons.water_drop_rounded,
    SensorParameter.wind => Icons.air_rounded,
    SensorParameter.pressure => Icons.speed_rounded,
    SensorParameter.light => Icons.light_mode_rounded,
    SensorParameter.rain => Icons.umbrella_rounded,
  };
}
