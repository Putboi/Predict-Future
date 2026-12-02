import 'package:flutter_test/flutter_test.dart';
import 'package:predict/core/utils/formatters.dart';
import 'package:predict/shared/models/enums.dart';

void main() {
  group('Unit conversion', () {
    test('converts celsius to fahrenheit', () {
      expect(convertTemperature(0, TemperatureUnit.fahrenheit), 32);
      expect(convertTemperature(100, TemperatureUnit.fahrenheit), 212);
    });

    test('converts wind speed', () {
      expect(convertWind(1, WindUnit.kilometersPerHour), closeTo(3.6, 0.001));
      expect(convertWind(1, WindUnit.knots), closeTo(1.94384, 0.0001));
    });

    test('converts pressure', () {
      expect(convertPressure(1000, PressureUnit.hectopascal), 1000);
      expect(
        convertPressure(1000, PressureUnit.millimetersOfMercury),
        closeTo(750.062, 0.01),
      );
    });
  });

  group('Relative time', () {
    test('handles recent and older timestamps', () {
      final now = DateTime(2026, 12, 2, 12, 0);
      expect(relativeTime(now, now: now), 'Baru saja');
      expect(
        relativeTime(now.subtract(const Duration(minutes: 5)), now: now),
        '5 menit lalu',
      );
      expect(
        relativeTime(now.subtract(const Duration(hours: 2)), now: now),
        '2 jam lalu',
      );
      expect(
        relativeTime(now.subtract(const Duration(days: 2)), now: now),
        '2 hari lalu',
      );
    });
  });

  group('Condition fallback', () {
    test('rain detected maps to rain', () {
      final condition = WeatherCondition.fallback(
        rainDetected: true,
        temperatureC: 28,
        lightLux: 1000,
        isNight: false,
      );
      expect(condition, WeatherCondition.rain);
    });

    test('night with no light is clear', () {
      final condition = WeatherCondition.fallback(
        rainDetected: false,
        temperatureC: 25,
        lightLux: 0,
        isNight: true,
      );
      expect(condition, WeatherCondition.nightClear);
    });
  });
}
