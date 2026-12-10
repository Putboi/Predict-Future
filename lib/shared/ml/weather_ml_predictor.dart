import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

import '../models/current_weather.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';

/// Ringkasan metadata dan metrik evaluasi model ML dari weather_model.json.
class MlModelInfo {
  const MlModelInfo({
    required this.modelVersion,
    required this.algorithm,
    required this.trainedAt,
    required this.datasetSource,
    required this.datasetRange,
    required this.hourlyRows,
    required this.dailyRows,
    required this.avgTempMae,
    required this.avgHumidityMae,
    required this.avgPressureMae,
    required this.avgWindMae,
    required this.avgRainAccuracy,
    required this.avgRainF1,
    required this.avgRainRocAuc,
  });

  final String modelVersion;
  final String algorithm;
  final String trainedAt;
  final String datasetSource;
  final String datasetRange;
  final int hourlyRows;
  final int dailyRows;
  final double avgTempMae;
  final double avgHumidityMae;
  final double avgPressureMae;
  final double avgWindMae;
  final double avgRainAccuracy;
  final double avgRainF1;
  final double avgRainRocAuc;
}

/// Predictor Machine Learning on-device berbasis Gradient Boosted Decision Trees
/// (GBDT) yang dilatih dari dataset historis Semarang 2021-2025 (43.824 baris).
///
/// Model dijalankan 100% di dalam aplikasi Flutter (tanpa server backend)
/// menggunakan input sensor real-time ESP32 dari Firebase Realtime Database.
class WeatherMlPredictor {
  WeatherMlPredictor({this.assetPath = 'assets/ml/weather_model.json'});

  final String assetPath;
  Map<String, dynamic>? _model;

  Future<Map<String, dynamic>> _loadModel() async {
    if (_model != null) return _model!;
    final raw = await rootBundle.loadString(assetPath);
    _model = jsonDecode(raw) as Map<String, dynamic>;
    return _model!;
  }

  /// Muat model dari string JSON secara langsung (berguna untuk unit test).
  void loadFromJsonString(String rawJson) {
    _model = jsonDecode(rawJson) as Map<String, dynamic>;
  }

  /// Baca metadata dan metrik evaluasi holdout 2025 dari aset model.
  Future<MlModelInfo> getModelInfo() async {
    final model = await _loadModel();
    final dataset = model['dataset'] as Map<String, dynamic>? ?? const {};
    final metrics =
        model['metrics_2025_holdout'] as Map<String, dynamic>? ?? const {};
    return MlModelInfo(
      modelVersion: model['model_version'] as String? ?? 'gbdt-semarang-v1',
      algorithm:
          model['algorithm'] as String? ??
          'Gradient Boosted Decision Trees (GBDT)',
      trainedAt: model['trained_at'] as String? ?? '-',
      datasetSource:
          dataset['source'] as String? ?? 'Open-Meteo ERA5 Semarang',
      datasetRange: dataset['range'] as String? ?? '2021-2025',
      hourlyRows: (dataset['hourly_rows'] as num?)?.toInt() ?? 43824,
      dailyRows: (dataset['daily_rows'] as num?)?.toInt() ?? 1826,
      avgTempMae: (metrics['avg_7d_temp_mae_c'] as num?)?.toDouble() ?? 0.70,
      avgHumidityMae:
          (metrics['avg_7d_humidity_mae_pct'] as num?)?.toDouble() ?? 5.00,
      avgPressureMae:
          (metrics['avg_7d_pressure_mae_hpa'] as num?)?.toDouble() ?? 0.86,
      avgWindMae: (metrics['avg_7d_wind_mae_ms'] as num?)?.toDouble() ?? 0.59,
      avgRainAccuracy:
          (metrics['avg_7d_rain_accuracy'] as num?)?.toDouble() ?? 0.72,
      avgRainF1: (metrics['avg_7d_rain_f1'] as num?)?.toDouble() ?? 0.70,
      avgRainRocAuc:
          (metrics['avg_7d_rain_roc_auc'] as num?)?.toDouble() ?? 0.742,
    );
  }

  double _evalTree(List<dynamic> nodes, List<double> x) {
    var idx = 0;
    while (true) {
      final node = nodes[idx] as List<dynamic>;
      if (node.length == 1) {
        return (node[0] as num).toDouble();
      }
      final feat = (node[0] as num).toInt();
      final thresh = (node[1] as num).toDouble();
      idx = x[feat] <= thresh
          ? (node[2] as num).toInt()
          : (node[3] as num).toInt();
    }
  }

  double _predictRegressor(Map<String, dynamic> model, List<double> x) {
    final init = (model['init'] as num).toDouble();
    final lr = (model['lr'] as num).toDouble();
    final trees = model['trees'] as List<dynamic>;
    var sum = 0.0;
    for (final t in trees) {
      sum += _evalTree(t as List<dynamic>, x);
    }
    return init + lr * sum;
  }

  double _predictProbability(Map<String, dynamic> model, List<double> x) {
    final raw = _predictRegressor(model, x).clamp(-30.0, 30.0);
    return 1.0 / (1.0 + math.exp(-raw));
  }

  int _dayOfYear(DateTime dt) {
    final startOfYear = DateTime(dt.year, 1, 1);
    return dt.difference(startOfYear).inDays + 1;
  }

  WeatherCondition _classifyDailyCondition({
    required double rainProbPct,
    required double tempMaxC,
    required double humidityPct,
    required double windSpeedMs,
  }) {
    if (rainProbPct >= 80 && windSpeedMs >= 4.0) {
      return WeatherCondition.thunderstorm;
    }
    if (rainProbPct >= 72) {
      return WeatherCondition.heavyRain;
    }
    if (rainProbPct >= 45) {
      return WeatherCondition.rain;
    }
    if (rainProbPct >= 28 || humidityPct >= 82) {
      return WeatherCondition.cloudy;
    }
    if (tempMaxC >= 31.5 && rainProbPct < 20) {
      return WeatherCondition.sunny;
    }
    return WeatherCondition.partlyCloudy;
  }

  WeatherCondition _classifyHourlyCondition({
    required double rainProbPct,
    required double tempC,
    required double humidityPct,
    required double windSpeedMs,
    required DateTime targetTime,
  }) {
    final isNight = targetTime.hour < 6 || targetTime.hour >= 18;
    if (rainProbPct >= 78 && windSpeedMs >= 4.5) {
      return WeatherCondition.thunderstorm;
    }
    if (rainProbPct >= 68) {
      return WeatherCondition.heavyRain;
    }
    if (rainProbPct >= 42) {
      return WeatherCondition.rain;
    }
    if (isNight) {
      return (rainProbPct >= 25 || humidityPct >= 85)
          ? WeatherCondition.nightCloudy
          : WeatherCondition.nightClear;
    }
    if (tempC >= 30.0 && rainProbPct < 22) {
      return WeatherCondition.sunny;
    }
    if (rainProbPct >= 25 || humidityPct >= 80) {
      return WeatherCondition.cloudy;
    }
    return WeatherCondition.partlyCloudy;
  }

  /// Prediksi cuaca harian 1 sampai 7 hari ke depan berbasis GBDT.
  Future<DailyForecastBundle> predictDaily({
    required CurrentWeather current,
    double pressureDelta24h = 0.0,
    int days = 7,
  }) async {
    final model = await _loadModel();
    final dailyMap = model['daily'] as Map<String, dynamic>;
    final modelVersion =
        model['model_version'] as String? ?? 'gbdt-semarang-v1';

    final now = current.updatedAt;
    final doy = _dayOfYear(now).toDouble();
    final daySin = math.sin(2.0 * math.pi * doy / 365.25);
    final dayCos = math.cos(2.0 * math.pi * doy / 365.25);

    // Urutan fitur harus persis sama dengan DAILY_FEATURES di train_weather_model.py:
    // [temp_avg, temp_min, temp_max, humidity_avg, pressure_avg, pressure_delta,
    //  wind_avg, light_lux_avg, rain_flag, day_sin, day_cos]
    final features = <double>[
      current.temperatureC,
      current.todayMinC,
      current.todayMaxC,
      current.humidityPct,
      current.pressureHpa,
      pressureDelta24h,
      current.windSpeedMs,
      current.lightLux.clamp(0.0, 100000.0),
      current.rainDetected ? 1.0 : 0.0,
      daySin,
      dayCos,
    ];

    final horizonCount = days.clamp(1, 7);
    final baseDate = DateTime(now.year, now.month, now.day);
    final result = <DailyForecast>[];

    for (var h = 1; h <= horizonCount; h++) {
      final hModels = dailyMap['$h'] as Map<String, dynamic>;

      var tMin = _predictRegressor(
        hModels['temp_min_c'] as Map<String, dynamic>,
        features,
      );
      var tMax = _predictRegressor(
        hModels['temp_max_c'] as Map<String, dynamic>,
        features,
      );
      var tAvg = _predictRegressor(
        hModels['temp_avg_c'] as Map<String, dynamic>,
        features,
      );
      final hum = _predictRegressor(
        hModels['humidity_pct'] as Map<String, dynamic>,
        features,
      ).clamp(20.0, 100.0);
      final pres = _predictRegressor(
        hModels['pressure_hpa'] as Map<String, dynamic>,
        features,
      ).clamp(970.0, 1040.0);
      final wind = _predictRegressor(
        hModels['wind_speed_ms'] as Map<String, dynamic>,
        features,
      ).clamp(0.0, 35.0);
      final rainProbPct =
          (_predictProbability(
                    hModels['rain_prob'] as Map<String, dynamic>,
                    features,
                  ) *
                  100.0)
              .clamp(0.0, 100.0);

      // Pastikan konsistensi fisik: tempMin <= tempAvg <= tempMax
      if (tMin > tMax) {
        final mid = (tMin + tMax) / 2.0;
        tMin = mid - 1.5;
        tMax = mid + 1.5;
      }
      tAvg = tAvg.clamp(tMin, tMax);

      final cond = _classifyDailyCondition(
        rainProbPct: rainProbPct,
        tempMaxC: tMax,
        humidityPct: hum,
        windSpeedMs: wind,
      );

      result.add(
        DailyForecast(
          date: baseDate.add(Duration(days: h)),
          tempMinC: double.parse(tMin.toStringAsFixed(1)),
          tempMaxC: double.parse(tMax.toStringAsFixed(1)),
          tempAvgC: double.parse(tAvg.toStringAsFixed(1)),
          humidityPct: double.parse(hum.toStringAsFixed(1)),
          pressureHpa: double.parse(pres.toStringAsFixed(1)),
          windSpeedMs: double.parse(wind.toStringAsFixed(1)),
          rainProbabilityPct: rainProbPct.roundToDouble(),
          condition: cond,
        ),
      );
    }

    return DailyForecastBundle(
      stationId: current.stationId,
      generatedAt: DateTime.now(),
      modelVersion: modelVersion,
      source: 'local_model',
      days: result,
    );
  }

  /// Prediksi cuaca per jam (hingga 48 jam ke depan) berbasis GBDT + interpolasi halus.
  Future<HourlyForecastBundle> predictHourly({
    required CurrentWeather current,
    double pressureDelta3h = 0.0,
    int hours = 48,
  }) async {
    final model = await _loadModel();
    final hourlyMap = model['hourly'] as Map<String, dynamic>;
    final anchorHorizons = (model['hourly_horizons'] as List<dynamic>)
        .map((e) => (e as num).toInt())
        .toList()
      ..sort();
    final modelVersion =
        model['model_version'] as String? ?? 'gbdt-semarang-v1';

    final now = current.updatedAt;
    final doy = _dayOfYear(now).toDouble();
    final hourVal = now.hour.toDouble();

    // Urutan fitur harus persis sama dengan HOURLY_FEATURES di train_weather_model.py:
    // [temperature_c, humidity_pct, pressure_hpa, pressure_delta_3h,
    //  wind_speed_ms, light_lux, rain_flag, hour_sin, hour_cos, day_sin, day_cos]
    final features = <double>[
      current.temperatureC,
      current.humidityPct,
      current.pressureHpa,
      pressureDelta3h,
      current.windSpeedMs,
      current.lightLux.clamp(0.0, 100000.0),
      current.rainDetected ? 1.0 : 0.0,
      math.sin(2.0 * math.pi * hourVal / 24.0),
      math.cos(2.0 * math.pi * hourVal / 24.0),
      math.sin(2.0 * math.pi * doy / 365.25),
      math.cos(2.0 * math.pi * doy / 365.25),
    ];

    // Hitung prediksi pada semua titik horizon model GBDT (1, 3, 6, 12, 18, 24, 36, 48 jam)
    final anchors = <int, _HourlyPoint>{
      0: _HourlyPoint(
        tempC: current.temperatureC,
        humPct: current.humidityPct,
        windMs: current.windSpeedMs,
        rainProbPct: current.rainDetected ? 80.0 : 15.0,
      ),
    };

    for (final h in anchorHorizons) {
      final hModels = hourlyMap['$h'] as Map<String, dynamic>;
      anchors[h] = _HourlyPoint(
        tempC: _predictRegressor(
          hModels['temperature_c'] as Map<String, dynamic>,
          features,
        ).clamp(15.0, 45.0),
        humPct: _predictRegressor(
          hModels['humidity_pct'] as Map<String, dynamic>,
          features,
        ).clamp(20.0, 100.0),
        windMs: _predictRegressor(
          hModels['wind_speed_ms'] as Map<String, dynamic>,
          features,
        ).clamp(0.0, 35.0),
        rainProbPct:
            (_predictProbability(
                      hModels['rain_prob'] as Map<String, dynamic>,
                      features,
                    ) *
                    100.0)
                .clamp(0.0, 100.0),
      );
    }

    final sortedKeys = anchors.keys.toList()..sort();
    final baseHour = DateTime(now.year, now.month, now.day, now.hour);
    final totalHours = hours.clamp(1, 48);
    final result = <HourlyForecast>[];

    for (var h = 1; h <= totalHours; h++) {
      final pt = _interpolateAnchor(h, sortedKeys, anchors);
      final targetTime = baseHour.add(Duration(hours: h));
      final cond = _classifyHourlyCondition(
        rainProbPct: pt.rainProbPct,
        tempC: pt.tempC,
        humidityPct: pt.humPct,
        windSpeedMs: pt.windMs,
        targetTime: targetTime,
      );

      result.add(
        HourlyForecast(
          time: targetTime,
          temperatureC: double.parse(pt.tempC.toStringAsFixed(1)),
          rainProbabilityPct: pt.rainProbPct.roundToDouble(),
          windSpeedMs: double.parse(pt.windMs.toStringAsFixed(1)),
          humidityPct: double.parse(pt.humPct.toStringAsFixed(1)),
          condition: cond,
        ),
      );
    }

    return HourlyForecastBundle(
      stationId: current.stationId,
      generatedAt: DateTime.now(),
      modelVersion: modelVersion,
      source: 'local_model',
      hours: result,
    );
  }

  _HourlyPoint _interpolateAnchor(
    int h,
    List<int> keys,
    Map<int, _HourlyPoint> anchors,
  ) {
    if (anchors.containsKey(h)) return anchors[h]!;
    var lower = keys.first;
    var upper = keys.last;
    for (final k in keys) {
      if (k <= h) lower = k;
      if (k >= h) {
        upper = k;
        break;
      }
    }
    if (lower == upper) return anchors[lower]!;
    final t = (h - lower) / (upper - lower);
    final a = anchors[lower]!;
    final b = anchors[upper]!;
    return _HourlyPoint(
      tempC: a.tempC + (b.tempC - a.tempC) * t,
      humPct: a.humPct + (b.humPct - a.humPct) * t,
      windMs: a.windMs + (b.windMs - a.windMs) * t,
      rainProbPct: a.rainProbPct + (b.rainProbPct - a.rainProbPct) * t,
    );
  }
}

class _HourlyPoint {
  const _HourlyPoint({
    required this.tempC,
    required this.humPct,
    required this.windMs,
    required this.rainProbPct,
  });

  final double tempC;
  final double humPct;
  final double windMs;
  final double rainProbPct;
}
