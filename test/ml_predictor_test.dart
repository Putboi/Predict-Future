import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:predict/shared/ml/micro_storm_fusion.dart';
import 'package:predict/shared/ml/weather_ml_predictor.dart';
import 'package:predict/shared/models/current_weather.dart';
import 'package:predict/shared/models/enums.dart';

void main() {
  test('WeatherMlPredictor produces valid 7-day, 48-hour, and XAI outputs from GBDT model', () async {
    final modelFile = File('assets/ml/weather_model.json');
    expect(modelFile.existsSync(), isTrue);

    final predictor = WeatherMlPredictor();
    predictor.loadFromJsonString(modelFile.readAsStringSync());

    final info = await predictor.getModelInfo();
    expect(info.modelVersion, 'hybrid-gbdt-tembalang-wmo96839-v3');
    expect(info.hourlyRows, greaterThan(100000));
    expect(info.sources.length, greaterThanOrEqualTo(4));
    expect(info.avgTempMae, lessThan(1.0));
    expect(info.avgRainAccuracy, greaterThan(0.80));
    expect(info.avgRainRocAuc, greaterThan(0.90));

    final sampleCurrent = CurrentWeather(
      stationId: 'STN-001',
      stationName: 'Stasiun Cuaca ESP32',
      isOnline: true,
      updatedAt: DateTime(2026, 12, 10, 15, 0),
      temperatureC: 28.4,
      feelsLikeC: 32.0,
      humidityPct: 86.0,
      pressureHpa: 985.6,
      windSpeedMs: 3.4,
      lightLux: 12000,
      rainDetected: false,
      rainIntensityPct: 0,
      condition: WeatherCondition.cloudy,
      conditionLabel: 'Berawan',
      todayMinC: 23.8,
      todayMaxC: 31.4,
      source: 'esp32_firebase',
    );

    final daily = await predictor.predictDaily(
      current: sampleCurrent,
      pressureDelta24h: -2.4,
      days: 7,
    );
    expect(daily.days.length, 7);
    expect(daily.modelVersion, 'hybrid-gbdt-tembalang-wmo96839-v3');
    for (final d in daily.days) {
      expect(d.tempMinC, lessThanOrEqualTo(d.tempAvgC));
      expect(d.tempAvgC, lessThanOrEqualTo(d.tempMaxC));
      expect(d.tempMinC, inInclusiveRange(15.0, 40.0));
      expect(d.humidityPct, inInclusiveRange(20.0, 100.0));
      expect(d.pressureHpa, inInclusiveRange(960.0, 1040.0));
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

    // Explainable AI (XAI) verification
    final xai = await predictor.explainDailyPrediction(
      current: sampleCurrent,
      pressureDelta24h: -2.4,
      horizonDay: 1,
    );
    expect(xai.horizonDay, 1);
    expect(xai.attributions.length, 7);
    expect(xai.predictedRainProbPct, inInclusiveRange(0.0, 100.0));
    expect(xai.summary.isNotEmpty, isTrue);
  });

  test('MicroStormFusionEngine distinguishes calm sky vs severe micro-storm convergence', () {
    final calmWeather = CurrentWeather(
      stationId: 'STN-001',
      stationName: 'Stasiun Cuaca ESP32',
      isOnline: true,
      updatedAt: DateTime(2026, 12, 10, 11, 0),
      temperatureC: 31.2,
      feelsLikeC: 33.0,
      humidityPct: 58.0,
      pressureHpa: 1011.5,
      windSpeedMs: 1.1,
      lightLux: 55000,
      rainDetected: false,
      rainIntensityPct: 0,
      condition: WeatherCondition.sunny,
      conditionLabel: 'Cerah',
      todayMinC: 25.0,
      todayMaxC: 33.0,
    );

    final calm = MicroStormFusionEngine.evaluate(
      weather: calmWeather,
      pressureDelta3h: 0.4,
    );
    expect(calm.level, StormRiskLevel.safe);
    expect(calm.riskScore, lessThan(28));

    final stormWeather = calmWeather.copyWith(
      humidityPct: 92.0,
      pressureHpa: 1001.5,
      windSpeedMs: 8.5,
      lightLux: 2500,
      rainDetected: true,
      rainIntensityPct: 72,
    );

    final storm = MicroStormFusionEngine.evaluate(
      weather: stormWeather,
      pressureDelta3h: -3.4,
    );
    expect(storm.level, StormRiskLevel.severe);
    expect(storm.riskScore, greaterThanOrEqualTo(75));
    expect(storm.activeTriggerCount, 5);
  });
}
