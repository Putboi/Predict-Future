import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../app/providers.dart';
import '../../features/settings/presentation/settings_controller.dart';
import '../ml/weather_ml_predictor.dart';
import '../models/current_weather.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';
import '../models/sensor_point.dart';
import '../models/station.dart';

final userPositionProvider = FutureProvider<Position?>((ref) async {
  if (kIsWeb) return null;
  if (!Platform.isAndroid && !Platform.isIOS) return null;
  try {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 6),
      ),
    );
  } catch (_) {
    return null;
  }
});

final stationSearchProvider = FutureProvider.autoDispose
    .family<List<Station>, String>((ref, query) async {
      final repository = ref.watch(weatherRepositoryProvider);
      final position = await ref.watch(userPositionProvider.future);
      return repository.getStations(
        query: query,
        lat: position?.latitude,
        lng: position?.longitude,
      );
    });

final stationDetailProvider = FutureProvider.autoDispose
    .family<Station, String>((ref, id) async {
      final repository = ref.watch(weatherRepositoryProvider);
      return repository.getStation(id);
    });

final selectedStationProvider = FutureProvider.autoDispose<Station?>((
  ref,
) async {
  final stationId = ref.watch(
    settingsControllerProvider.select((s) => s.selectedStationId),
  );
  final repository = ref.watch(weatherRepositoryProvider);
  return repository.getStation(stationId);
});

final currentWeatherProvider = FutureProvider.autoDispose
    .family<CurrentWeather, String>((ref, stationId) async {
      final repository = ref.watch(weatherRepositoryProvider);
      final cache = ref.watch(weatherCacheProvider);
      try {
        final weather = await repository.getCurrent(stationId);
        if (weather.isOnline) {
          await cache.saveCurrent(weather);
        }
        return weather;
      } catch (_) {
        final isMock = ref.read(settingsControllerProvider).useMockData;
        if (isMock && ref.read(mockScenarioProvider) == MockScenario.error) {
          rethrow;
        }
        final cached = cache.loadCurrent(stationId);
        if (cached != null) return cached;
        rethrow;
      }
    });

typedef HourlyRequest = ({String stationId, int hours});

final hourlyForecastProvider = FutureProvider.autoDispose
    .family<HourlyForecastBundle, HourlyRequest>((ref, request) async {
      final repository = ref.watch(weatherRepositoryProvider);
      final cache = ref.watch(weatherCacheProvider);
      final key = 'hourly_${request.stationId}_${request.hours}';
      try {
        final bundle = await repository.getHourlyForecast(
          request.stationId,
          hours: request.hours,
        );
        await cache.saveJson(key, bundle.toJson());
        return bundle;
      } catch (_) {
        final isMock = ref.read(settingsControllerProvider).useMockData;
        if (isMock && ref.read(mockScenarioProvider) == MockScenario.error) {
          rethrow;
        }
        final cached = cache.loadJson(key);
        if (cached != null) return HourlyForecastBundle.fromJson(cached);
        rethrow;
      }
    });

typedef DailyRequest = ({String stationId, int days});

final dailyForecastProvider = FutureProvider.autoDispose
    .family<DailyForecastBundle, DailyRequest>((ref, request) async {
      final repository = ref.watch(weatherRepositoryProvider);
      final cache = ref.watch(weatherCacheProvider);
      final key = 'daily_${request.stationId}_${request.days}';
      try {
        final bundle = await repository.getDailyForecast(
          request.stationId,
          days: request.days,
        );
        await cache.saveJson(key, bundle.toJson());
        return bundle;
      } catch (_) {
        final isMock = ref.read(settingsControllerProvider).useMockData;
        if (isMock && ref.read(mockScenarioProvider) == MockScenario.error) {
          rethrow;
        }
        final cached = cache.loadJson(key);
        if (cached != null) return DailyForecastBundle.fromJson(cached);
        rethrow;
      }
    });

typedef HistoryRequest = ({
  String stationId,
  SensorParameter param,
  HistoryRange range,
});

final historyProvider = FutureProvider.autoDispose
    .family<List<SensorPoint>, HistoryRequest>((ref, request) async {
      final repository = ref.watch(weatherRepositoryProvider);
      final cache = ref.watch(weatherCacheProvider);
      final key =
          'history_${request.stationId}_${request.param.name}_${request.range.name}';
      try {
        final points = await repository.getHistory(
          request.stationId,
          param: request.param,
          range: request.range,
        );
        await cache.saveJsonList(key, points.map((e) => e.toJson()).toList());
        return points;
      } catch (_) {
        final isMock = ref.read(settingsControllerProvider).useMockData;
        if (isMock && ref.read(mockScenarioProvider) == MockScenario.error) {
          rethrow;
        }
        final cached = cache.loadJsonList(key);
        if (cached != null) {
          return cached
              .whereType<Map<String, dynamic>>()
              .map(SensorPoint.fromJson)
              .toList();
        }
        rethrow;
      }
    });

final selectedChartParamProvider = StateProvider<SensorParameter>(
  (ref) => SensorParameter.temperature,
);

final selectedHistoryRangeProvider = StateProvider<HistoryRange>(
  (ref) => HistoryRange.oneDay,
);

final showPredictionOverlayProvider = StateProvider<bool>((ref) => false);

final selectedXaiHorizonProvider = StateProvider<int>((ref) => 1);

/// Menghitung perubahan tekanan udara BMP180 (hPa) dalam 3 jam terakhir.
final pressureDelta3hProvider = FutureProvider.autoDispose.family<double, String>((
  ref,
  stationId,
) async {
  try {
    final current = await ref.watch(currentWeatherProvider(stationId).future);
    if (current.pressureHpa <= 800) return 0.0;
    final points = await ref.watch(
      historyProvider((
        stationId: stationId,
        param: SensorParameter.pressure,
        range: HistoryRange.oneDay,
      )).future,
    );
    final valid = points.where((p) => p.value > 800).toList();
    if (valid.isEmpty) return 0.0;
    final target = DateTime.now().subtract(const Duration(hours: 3));
    var closest = valid.first;
    var bestDiff = closest.time.difference(target).abs();
    for (final p in valid) {
      final diff = p.time.difference(target).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        closest = p;
      }
    }
    return (current.pressureHpa - closest.value).clamp(-15.0, 15.0);
  } catch (_) {
    return 0.0;
  }
});

typedef XaiRequest = ({String stationId, int horizonDay});

/// Provider Explainable AI (XAI) untuk menjelaskan kontribusi sensor ESP32
/// terhadap prediksi model GBDT pada horizon tertentu (H+1..H+7).
final mlExplanationProvider = FutureProvider.autoDispose
    .family<MlPredictionExplanation?, XaiRequest>((ref, request) async {
      try {
        final current = await ref.watch(
          currentWeatherProvider(request.stationId).future,
        );
        final delta3h =
            await ref.watch(pressureDelta3hProvider(request.stationId).future);
        final predictor = ref.watch(weatherMlPredictorProvider);
        return await predictor.explainDailyPrediction(
          current: current,
          pressureDelta24h: delta3h,
          horizonDay: request.horizonDay,
        );
      } catch (_) {
        return null;
      }
    });
