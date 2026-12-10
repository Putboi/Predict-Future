import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:predict/shared/ml/weather_ml_predictor.dart';
import 'package:predict/shared/models/current_weather.dart';
import 'package:predict/shared/models/enums.dart';

void main() {
  test('WeatherMlPredictor produces valid 7-day and 48-hour forecasts from GBDT model', () async {
    final modelFile = File('assets/ml/weather_model.json');
    expect(modelFile.existsSync(), isTrue);

    final predictor = WeatherMlPredictor();
    predictor.loadFromJsonString(modelFile.readAsStringSync());

    final info = await predictor.getModelInfo();
    expect(info.modelVersion, 'gbdt-semarang-2021-2025-v1');
    expect(info.hourlyRows, greaterThan(40000));
    expect(info.avgTempMae, lessThan(1.5));
    expect(info.avgRainAccuracy, greaterThan(0.6));

    final sampleCurrent = CurrentWeather(
      stationId: 'STN-001',
      stationName: 'Stasiun Cuaca ESP32',
      isOnline: true,
      updatedAt: DateTime(2026, 12, 10, 15, 0),
      temperatureC: 30.8,
      feelsLikeC: 34.5,
      humidityPct: 74.0,
      pressureHpa: 1007.2,
      windSpeedMs: 2.4,
      lightLux: 42000,
      rainDetected: false,
      rainIntensityPct: 0,
      condition: WeatherCondition.partlyCloudy,
      conditionLabel: 'Cerah Berawan',
      todayMinC: 25.1,
      todayMaxC: 32.4,
      source: 'esp32_firebase',
    );

    final daily = await predictor.predictDaily(
      current: sampleCurrent,
      pressureDelta24h: -1.4,
      days: 7,
    );
    expect(daily.days.length, 7);
    expect(daily.modelVersion, 'gbdt-semarang-2021-2025-v1');
    for (final d in daily.days) {
      expect(d.tempMinC, lessThanOrEqualTo(d.tempAvgC));
      expect(d.tempAvgC, lessThanOrEqualTo(d.tempMaxC));
      expect(d.tempMinC, inInclusiveRange(15.0, 40.0));
      expect(d.humidityPct, inInclusiveRange(20.0, 100.0));
      expect(d.pressureHpa, inInclusiveRange(970.0, 1040.0));
      expect(d.rainProbabilityPct, inInclusiveRange(0.0, 100.0));
    }

    final hourly = await predictor.predictHourly(
      current: sampleCurrent,
      pressureDelta3h: -0.8,
      hours: 48,
    );
    expect(hourly.hours.length, 48);
    for (final h in hourly.hours) {
      expect(h.temperatureC, inInclusiveRange(15.0, 45.0));
      expect(h.humidityPct, inInclusiveRange(20.0, 100.0));
      expect(h.rainProbabilityPct, inInclusiveRange(0.0, 100.0));
    }
  });
}
