import 'package:flutter_test/flutter_test.dart';
import 'package:predict/core/utils/formatters.dart';
import 'package:predict/shared/models/current_weather.dart';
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

    test('morning WIB +07:00 timestamp with bright light resolves to sunny (not night)', () {
      final weather = CurrentWeather.fromJson({
        'station_id': 'STN-001',
        'station_name': 'Stasiun Cuaca ESP32',
        'is_online': true,
        'updated_at': '2026-12-16T07:15:25+07:00',
        'temperature_c': 25.8,
        'humidity_pct': 60.5,
        'pressure_hpa': 985.49,
        'wind_speed_ms': 0.0,
        'light_lux': 86959,
        'rain_detected': false,
        'rain_intensity_pct': 0,
      });
      expect(weather.updatedAt.isUtc, isFalse);
      expect(weather.condition, WeatherCondition.sunny);
    });
  });
}
