import 'package:flutter_test/flutter_test.dart';
import 'package:predict/features/alerts/domain/alert_thresholds.dart';
import 'package:predict/features/alerts/domain/weather_alert.dart';
import 'package:predict/features/alerts/services/alert_engine.dart';
import 'package:predict/shared/models/current_weather.dart';
import 'package:predict/shared/models/enums.dart';

CurrentWeather weather({
  double temperature = 30,
  double wind = 3,
  bool rain = false,
  double rainIntensity = 0,
}) {
  return CurrentWeather(
    stationId: 'STN-001',
    stationName: 'Stasiun Kampus',
    isOnline: true,
    updatedAt: DateTime(2026, 12, 2, 10, 30),
    temperatureC: temperature,
    feelsLikeC: temperature + 2,
    humidityPct: 70,
    pressureHpa: 1009,
    windSpeedMs: wind,
    lightLux: 50000,
    rainDetected: rain,
    rainIntensityPct: rainIntensity,
    condition: rain ? WeatherCondition.rain : WeatherCondition.sunny,
    conditionLabel: rain ? 'Hujan' : 'Cerah',
    todayMinC: 25,
    todayMaxC: 33,
  );
}

void main() {
  const engine = AlertEngine();
  const thresholds = AlertThresholds();

  test('no alerts for normal weather', () {
    final result = engine.evaluate(
      weather: weather(),
      thresholds: thresholds,
    );
    expect(result, isEmpty);
  });

  test('high temperature produces warning', () {
    final result = engine.evaluate(
      weather: weather(temperature: 36),
      thresholds: thresholds,
    );
    expect(result.any((e) => e.type == AlertType.highTemperature), isTrue);
  });

  test('very high temperature escalates to danger', () {
    final result = engine.evaluate(
      weather: weather(temperature: 39),
      thresholds: thresholds,
    );
    final alert = result.firstWhere(
      (e) => e.type == AlertType.highTemperature,
    );
    expect(alert.severity, AlertSeverity.danger);
  });

  test('strong wind produces alert', () {
    final result = engine.evaluate(
      weather: weather(wind: 12),
      thresholds: thresholds,
    );
    expect(result.any((e) => e.type == AlertType.strongWind), isTrue);
  });

  test('rain alert respects enabled flag', () {
    final enabled = engine.evaluate(
      weather: weather(rain: true, rainIntensity: 20),
      thresholds: thresholds,
    );
    expect(enabled.any((e) => e.type == AlertType.rain), isTrue);

    final disabled = engine.evaluate(
      weather: weather(rain: true, rainIntensity: 20),
      thresholds: thresholds.copyWith(rainAlertEnabled: false),
    );
    expect(disabled.any((e) => e.type == AlertType.rain), isFalse);
  });

  test('pressure drop alert when drop exceeds threshold', () {
    final result = engine.evaluate(
      weather: weather(),
      thresholds: thresholds,
      pressureDropHpa: 4,
    );
    expect(result.any((e) => e.type == AlertType.pressureDrop), isTrue);
  });
}
