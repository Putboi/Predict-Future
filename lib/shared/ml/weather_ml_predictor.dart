import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

import '../models/current_weather.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';

/// Metadata satu sumber dataset yang digunakan untuk melatih/kalibrasi model ML.
class DatasetSourceInfo {
  const DatasetSourceInfo({
    required this.name,
    required this.location,
    required this.range,
    required this.records,
    required this.role,
  });

  final String name;
  final String location;
  final String range;
  final String records;
  final String role;
}

/// Ringkasan metadata dan metrik evaluasi model ML dari weather_model.json.
class MlModelInfo {
  const MlModelInfo({
    required this.modelVersion,
    required this.algorithm,
    required this.trainedAt,
    required this.datasetSource,
    required this.datasetLocation,
    required this.datasetRange,
    required this.evaluationLabel,
    required this.hourlyRows,
    required this.dailyRows,
    required this.avgTempMae,
    required this.avgHumidityMae,
    required this.avgPressureMae,
    required this.avgWindMae,
    required this.h1AvgR2Pct,
    required this.avgRainAccuracy,
    required this.avgRainF1,
    required this.avgRainRocAuc,
    required this.referencePressureHpa,
    required this.sources,
  });

  final String modelVersion;
  final String algorithm;
  final String trainedAt;
  final String datasetSource;
  final String datasetLocation;
  final String datasetRange;
  final String evaluationLabel;
  final int hourlyRows;
  final int dailyRows;
  final double avgTempMae;
  final double avgHumidityMae;
  final double avgPressureMae;
  final double avgWindMae;
  final double h1AvgR2Pct;
  final double avgRainAccuracy;
  final double avgRainF1;
  final double avgRainRocAuc;
  final double referencePressureHpa;
  final List<DatasetSourceInfo> sources;
}

/// Kontribusi satu faktor sensor terhadap prediksi model ML (Explainable AI).
class FeatureAttribution {
  const FeatureAttribution({
    required this.factorName,
    required this.sensorLabel,
    required this.readingText,
    required this.rainDeltaPct,
    required this.tempDeltaC,
  });

  final String factorName;
  final String sensorLabel;
  final String readingText;
  final double rainDeltaPct;
  final double tempDeltaC;
}

/// Hasil penjelasan Explainable AI (XAI) berbasis atribusi perturbasi GBDT.
class MlPredictionExplanation {
  const MlPredictionExplanation({
    required this.horizonDay,
    required this.baseRainProbPct,
    required this.predictedRainProbPct,
    required this.baseTempC,
    required this.predictedTempC,
    required this.attributions,
    required this.summary,
    required this.modelVersion,
  });

  final int horizonDay;
  final double baseRainProbPct;
  final double predictedRainProbPct;
  final double baseTempC;
  final double predictedTempC;
  final List<FeatureAttribution> attributions;
  final String summary;
  final String modelVersion;
}

/// Predictor Machine Learning on-device berbasis Hybrid Linear-Boosted GBDT
/// (50% Regularized Ridge/Logistic + 50% Stochastic GBDT) yang dilatih dari
/// fusi multi-dataset Tembalang, Semarang 2015–2026 (Open-Meteo 214 m +
/// NASA POWER + NOAA ONI; 104.688 baris per jam).
///
/// Model dijalankan 100% di dalam aplikasi Flutter (tanpa server backend)
/// menggunakan input 5 sensor real-time ESP32 dari Firebase Realtime Database.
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

  /// Baca metadata dataset multi-sumber dan metrik evaluasi holdout terbaru.
  Future<MlModelInfo> getModelInfo() async {
    final model = await _loadModel();
    final dataset = model['dataset'] as Map<String, dynamic>? ?? const {};
    final metrics =
        (model['metrics_holdout'] as Map<String, dynamic>?) ??
        (model['metrics_2025_holdout'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};

    final rawSources = dataset['sources'] as List<dynamic>? ?? const [];
    final parsedSources = rawSources.whereType<Map<String, dynamic>>().map((s) {
      return DatasetSourceInfo(
        name: s['name'] as String? ?? '-',
        location: s['location'] as String? ?? 'Tembalang, Semarang',
        range: s['range'] as String? ?? '-',
        records: s['records'] as String? ?? '-',
        role: s['role'] as String? ?? '-',
      );
    }).toList();

    return MlModelInfo(
      modelVersion:
          model['model_version'] as String? ?? 'hybrid-gbdt-tembalang-v2',
      algorithm:
          model['algorithm'] as String? ??
          'Hybrid Linear-Boosted GBDT (Ridge/Logistic + Stochastic GBDT)',
      trainedAt: model['trained_at'] as String? ?? '-',
      datasetSource:
          dataset['source'] as String? ??
          'Multi-Source Fusion Tembalang (Open-Meteo 214m + NASA POWER + NOAA ONI)',
      datasetLocation:
          dataset['location'] as String? ??
          'Tembalang, Semarang (-7.052°S, 110.440°E, 214 mdpl)',
      datasetRange:
          dataset['range'] as String? ?? '2015-01-01 s/d 2026-12-10',
      evaluationLabel:
          dataset['evaluation_year'] as String? ?? 'Holdout 2026 (344 hari)',
      hourlyRows: (dataset['hourly_rows'] as num?)?.toInt() ?? 104688,
      dailyRows: (dataset['daily_rows'] as num?)?.toInt() ?? 4362,
      avgTempMae: (metrics['avg_7d_temp_mae_c'] as num?)?.toDouble() ?? 0.56,
      avgHumidityMae:
          (metrics['avg_7d_humidity_mae_pct'] as num?)?.toDouble() ?? 4.03,
      avgPressureMae:
          (metrics['avg_7d_pressure_mae_hpa'] as num?)?.toDouble() ?? 0.83,
      avgWindMae: (metrics['avg_7d_wind_mae_ms'] as num?)?.toDouble() ?? 0.50,
      h1AvgR2Pct: (metrics['h1_avg_r2_pct'] as num?)?.toDouble() ?? 78.1,
      avgRainAccuracy:
          (metrics['avg_7d_rain_accuracy'] as num?)?.toDouble() ?? 0.855,
      avgRainF1: (metrics['avg_7d_rain_f1'] as num?)?.toDouble() ?? 0.862,
      avgRainRocAuc:
          (metrics['avg_7d_rain_roc_auc'] as num?)?.toDouble() ?? 0.916,
      referencePressureHpa:
          (model['reference_pressure_hpa'] as num?)?.toDouble() ?? 986.0,
      sources: parsedSources,
    );
  }

  /// Titik embun Magnus-Tetens (°C) diturunkan langsung dari sensor DHT22.
  double _dewPointC(double tempC, double rhPct) {
    final rh = rhPct.clamp(1.0, 100.0);
    final gamma = math.log(rh / 100.0) + (17.67 * tempC) / (243.5 + tempC);
    return (243.5 * gamma) / (17.67 - gamma);
  }

  /// Vapor Pressure Deficit (kPa) diturunkan langsung dari sensor DHT22.
  double _vpdKpa(double tempC, double rhPct) {
    final es = 0.6108 * math.exp((17.27 * tempC) / (tempC + 237.3));
    final rh = rhPct.clamp(1.0, 100.0);
    return es * (1.0 - rh / 100.0);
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

  double _evalLinear(Map<String, dynamic> lin, List<double> x) {
    var total = (lin['b'] as num).toDouble();
    final weights = lin['w'] as List<dynamic>;
    final len = math.min(weights.length, x.length);
    for (var i = 0; i < len; i++) {
      total += (weights[i] as num).toDouble() * x[i];
    }
    return total;
  }

  double _evalGbdtRaw(Map<String, dynamic> model, List<double> x) {
    final init = (model['init'] as num).toDouble();
    final lr = (model['lr'] as num).toDouble();
    final trees = model['trees'] as List<dynamic>;
    var sum = 0.0;
    for (final t in trees) {
      sum += _evalTree(t as List<dynamic>, x);
    }
    return init + lr * sum;
  }

  double _predictRegressor(Map<String, dynamic> model, List<double> x) {
    final pGbdt = _evalGbdtRaw(model, x);
    final lin = model['lin'] as Map<String, dynamic>?;
    if (lin == null) return pGbdt;
    final alpha = (model['alpha'] as num?)?.toDouble() ?? 0.5;
    final pLin = _evalLinear(lin, x);
    return alpha * pLin + (1.0 - alpha) * pGbdt;
  }

  double _predictProbability(Map<String, dynamic> model, List<double> x) {
    final rawGbdt = _evalGbdtRaw(model, x).clamp(-30.0, 30.0);
    final pGbdt = 1.0 / (1.0 + math.exp(-rawGbdt));
    final lin = model['lin'] as Map<String, dynamic>?;
    if (lin == null) return pGbdt;
    final alpha = (model['alpha'] as num?)?.toDouble() ?? 0.5;
    final rawLin = _evalLinear(lin, x).clamp(-30.0, 30.0);
    final pLin = 1.0 / (1.0 + math.exp(-rawLin));
    return alpha * pLin + (1.0 - alpha) * pGbdt;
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

    final refPressure =
        (model['reference_pressure_hpa'] as num?)?.toDouble() ?? 986.0;
    final defaultOni = (model['default_oni_anom'] as num?)?.toDouble() ?? 0.0;
    final effectivePressure =
        current.pressureHpa > 800 ? current.pressureHpa : refPressure;
    final dewPoint = _dewPointC(current.temperatureC, current.humidityPct);
    final dewSpread = current.temperatureC - dewPoint;
    final vpd = _vpdKpa(current.temperatureC, current.humidityPct);

    // Urutan fitur harus persis sama dengan DAILY_FEATURES di train_weather_model.py:
    // [temp_avg, temp_min, temp_max, humidity_avg, pressure_avg, pressure_delta,
    //  wind_avg, light_lux_avg, rain_flag, dew_point_c, dew_point_spread, vpd_kpa,
    //  day_sin, day_cos, oni_anom]
    final features = <double>[
      current.temperatureC,
      current.todayMinC,
      current.todayMaxC,
      current.humidityPct,
      effectivePressure,
      pressureDelta24h,
      current.windSpeedMs,
      current.lightLux.clamp(0.0, 100000.0),
      current.rainDetected ? 1.0 : 0.0,
      dewPoint,
      dewSpread,
      vpd,
      daySin,
      dayCos,
      defaultOni,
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
      ).clamp(960.0, 1040.0);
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

  /// Explainable AI (XAI) on-device: menghitung kontribusi masing-masing sensor
  /// ESP32 terhadap prediksi hujan (%) dan suhu (°C) pada horizon [horizonDay]
  /// (1..7) dengan teknik baseline-occlusion attribution (ala SHAP) pada GBDT.
  Future<MlPredictionExplanation> explainDailyPrediction({
    required CurrentWeather current,
    double pressureDelta24h = 0.0,
    int horizonDay = 1,
  }) async {
    final model = await _loadModel();
    final dailyMap = model['daily'] as Map<String, dynamic>;
    final modelVersion =
        model['model_version'] as String? ?? 'gbdt-semarang-v1';
    final dayKey = '${horizonDay.clamp(1, 7)}';
    final hModels = dailyMap[dayKey] as Map<String, dynamic>;
    final rainModel = hModels['rain_prob'] as Map<String, dynamic>;
    final tempModel = hModels['temp_avg_c'] as Map<String, dynamic>;

    final now = current.updatedAt;
    final doy = _dayOfYear(now).toDouble();
    final daySin = math.sin(2.0 * math.pi * doy / 365.25);
    final dayCos = math.cos(2.0 * math.pi * doy / 365.25);

    final refPressure =
        (model['reference_pressure_hpa'] as num?)?.toDouble() ?? 986.0;
    final defaultOni = (model['default_oni_anom'] as num?)?.toDouble() ?? 0.0;

    // Baseline klimatologis rata-rata Tembalang 2015–2026 (214 mdpl):
    // [temp_avg, temp_min, temp_max, humidity_avg, pressure_avg, pressure_delta,
    //  wind_avg, light_lux_avg, rain_flag, dew_point_c, dew_point_spread, vpd_kpa,
    //  day_sin, day_cos, oni_anom]
    const baseTempC = 26.8;
    const baseRhPct = 78.5;
    final baseDew = _dewPointC(baseTempC, baseRhPct);
    final baseSpread = baseTempC - baseDew;
    final baseVpd = _vpdKpa(baseTempC, baseRhPct);
    final baseline = <double>[
      baseTempC,
      23.5,
      30.8,
      baseRhPct,
      refPressure,
      0.0,
      1.8,
      30000.0,
      0.0,
      baseDew,
      baseSpread,
      baseVpd,
      0.0,
      0.0,
      0.0,
    ];

    final effectivePressure =
        current.pressureHpa > 800 ? current.pressureHpa : refPressure;
    final liveDew = _dewPointC(current.temperatureC, current.humidityPct);
    final liveSpread = current.temperatureC - liveDew;
    final liveVpd = _vpdKpa(current.temperatureC, current.humidityPct);
    final live = <double>[
      current.temperatureC,
      current.todayMinC,
      current.todayMaxC,
      current.humidityPct,
      effectivePressure,
      pressureDelta24h,
      current.windSpeedMs,
      current.lightLux.clamp(0.0, 100000.0),
      current.rainDetected ? 1.0 : 0.0,
      liveDew,
      liveSpread,
      liveVpd,
      daySin,
      dayCos,
      defaultOni,
    ];

    final baseRainPct = _predictProbability(rainModel, baseline) * 100.0;
    final liveRainPct = _predictProbability(rainModel, live) * 100.0;
    final baseTemp = _predictRegressor(tempModel, baseline);
    final liveTemp = _predictRegressor(tempModel, live);

    // Kelompokkan indeks fitur per sensor fisik ESP32 + musim Tembalang
    final groups = <({
      String name,
      String sensor,
      String reading,
      List<int> indices,
    })>[
      (
        name: 'Kelembapan & Titik Embun',
        sensor: 'DHT22',
        reading:
            '${current.humidityPct.toStringAsFixed(0)}% (Td ${liveDew.toStringAsFixed(1)}°C)',
        indices: const [3, 9, 10, 11],
      ),
      (
        name: 'Tekanan & Tren ΔP',
        sensor: 'BMP180',
        reading:
            '${effectivePressure.toStringAsFixed(0)} hPa (${pressureDelta24h >= 0 ? '+' : ''}${pressureDelta24h.toStringAsFixed(1)})',
        indices: const [4, 5],
      ),
      (
        name: 'Suhu Lingkungan',
        sensor: 'DHT22',
        reading: '${current.temperatureC.toStringAsFixed(1)} °C',
        indices: const [0, 1, 2],
      ),
      (
        name: 'Kecepatan Angin',
        sensor: 'Anemometer',
        reading: '${current.windSpeedMs.toStringAsFixed(1)} m/s',
        indices: const [6],
      ),
      (
        name: 'Intensitas Cahaya',
        sensor: 'LDR',
        reading: current.lightLux >= 1000
            ? '${(current.lightLux / 1000).toStringAsFixed(1)}k lux'
            : '${current.lightLux.toStringAsFixed(0)} lux',
        indices: const [7],
      ),
      (
        name: 'Status Hujan Saat Ini',
        sensor: 'Rain FC-37',
        reading: current.rainDetected ? 'Basah' : 'Kering',
        indices: const [8],
      ),
      (
        name: 'Pola Musim & ENSO (ONI)',
        sensor: 'Kalender',
        reading: 'Bulan ${now.month} (ONI ${defaultOni >= 0 ? '+' : ''}${defaultOni.toStringAsFixed(1)})',
        indices: const [12, 13, 14],
      ),
    ];

    // Hitung raw marginal occlusion effect untuk setiap kelompok sensor
    final rawRainDeltas = <double>[];
    final rawTempDeltas = <double>[];
    for (final g in groups) {
      final ablated = List<double>.from(live);
      for (final idx in g.indices) {
        ablated[idx] = baseline[idx];
      }
      final ablatedRain = _predictProbability(rainModel, ablated) * 100.0;
      final ablatedTemp = _predictRegressor(tempModel, ablated);
      rawRainDeltas.add(liveRainPct - ablatedRain);
      rawTempDeltas.add(liveTemp - ablatedTemp);
    }

    // Normalisasi aditif ringan agar total kontribusi konsisten dengan selisih (live - base)
    final rainTotalDiff = liveRainPct - baseRainPct;
    final rawRainSum = rawRainDeltas.fold<double>(0.0, (a, b) => a + b);
    final rainScale =
        rawRainSum.abs() > 0.5 ? (rainTotalDiff / rawRainSum).clamp(0.4, 2.2) : 1.0;

    final attributions = <FeatureAttribution>[];
    for (var i = 0; i < groups.length; i++) {
      final g = groups[i];
      attributions.add(
        FeatureAttribution(
          factorName: g.name,
          sensorLabel: g.sensor,
          readingText: g.reading,
          rainDeltaPct: double.parse(
            (rawRainDeltas[i] * rainScale).toStringAsFixed(1),
          ),
          tempDeltaC: double.parse(rawTempDeltas[i].toStringAsFixed(2)),
        ),
      );
    }

    attributions.sort(
      (a, b) => b.rainDeltaPct.abs().compareTo(a.rainDeltaPct.abs()),
    );

    final top = attributions.first;
    final second = attributions.length > 1 ? attributions[1] : null;
    final direction = rainTotalDiff >= 0 ? 'meningkat' : 'menurun';
    final summary =
        'Pada H+$horizonDay, peluang hujan diprediksi ${liveRainPct.toStringAsFixed(0)}% '
        '($direction ${rainTotalDiff.abs().toStringAsFixed(0)}% dari baseline Semarang ${baseRainPct.toStringAsFixed(0)}%). '
        'Faktor paling dominan adalah ${top.factorName} (${top.sensorLabel}: ${top.readingText})'
        '${second != null && second.rainDeltaPct.abs() >= 1.5 ? ' dan ${second.factorName} (${second.sensorLabel})' : ''}.';

    return MlPredictionExplanation(
      horizonDay: horizonDay.clamp(1, 7),
      baseRainProbPct: double.parse(baseRainPct.toStringAsFixed(1)),
      predictedRainProbPct: double.parse(liveRainPct.toStringAsFixed(1)),
      baseTempC: double.parse(baseTemp.toStringAsFixed(1)),
      predictedTempC: double.parse(liveTemp.toStringAsFixed(1)),
      attributions: attributions,
      summary: summary,
      modelVersion: modelVersion,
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

    final refPressure =
        (model['reference_pressure_hpa'] as num?)?.toDouble() ?? 986.0;
    final defaultOni = (model['default_oni_anom'] as num?)?.toDouble() ?? 0.0;
    final effectivePressure =
        current.pressureHpa > 800 ? current.pressureHpa : refPressure;
    final dewPoint = _dewPointC(current.temperatureC, current.humidityPct);
    final dewSpread = current.temperatureC - dewPoint;
    final vpd = _vpdKpa(current.temperatureC, current.humidityPct);

    // Urutan fitur harus persis sama dengan HOURLY_FEATURES di train_weather_model.py:
    // [temperature_c, humidity_pct, pressure_hpa, pressure_delta_3h,
    //  wind_speed_ms, light_lux, rain_flag, dew_point_c, dew_point_spread, vpd_kpa,
    //  hour_sin, hour_cos, day_sin, day_cos, oni_anom]
    final features = <double>[
      current.temperatureC,
      current.humidityPct,
      effectivePressure,
      pressureDelta3h,
      current.windSpeedMs,
      current.lightLux.clamp(0.0, 100000.0),
      current.rainDetected ? 1.0 : 0.0,
      dewPoint,
      dewSpread,
      vpd,
      math.sin(2.0 * math.pi * hourVal / 24.0),
      math.cos(2.0 * math.pi * hourVal / 24.0),
      math.sin(2.0 * math.pi * doy / 365.25),
      math.cos(2.0 * math.pi * doy / 365.25),
      defaultOni,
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
