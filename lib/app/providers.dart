import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/env.dart';
import '../core/update/app_updater.dart';
import '../features/alerts/services/background_monitor_service.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/settings/data/settings_repository.dart';
import '../features/settings/presentation/settings_controller.dart';
import '../shared/data/bmkg_tembalang_service.dart';
import '../shared/data/external_weather_reference_service.dart';
import '../shared/data/firebase_weather_repository.dart';
import '../shared/data/mock_weather_repository.dart';
import '../shared/data/remote_weather_repository.dart';
import '../shared/data/weather_cache.dart';
import '../shared/data/weather_repository.dart';
import '../shared/ml/weather_ml_predictor.dart';
import '../shared/models/enums.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(sharedPreferencesProvider));
});

final weatherCacheProvider = Provider<WeatherCache>((ref) {
  return WeatherCache(ref.watch(sharedPreferencesProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return MockAuthRepository(prefs: ref.watch(sharedPreferencesProvider));
});

final mockScenarioProvider = StateProvider<MockScenario>(
  (ref) => MockScenario.normal,
);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        try {
          final token = await const FlutterSecureStorage().read(
            key: 'auth_token',
          );
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
        } catch (_) {
          // Token is optional for public endpoints.
        }
        handler.next(options);
      },
    ),
  );
  return dio;
});

final weatherMlPredictorProvider = Provider<WeatherMlPredictor>((ref) {
  return WeatherMlPredictor();
});

final appUpdaterServiceProvider = Provider<AppUpdaterService>((ref) {
  return AppUpdaterService();
});

final backgroundMonitorServiceProvider = Provider<BackgroundMonitorService>((
  ref,
) {
  return const BackgroundMonitorService();
});

final bmkgTembalangServiceProvider = Provider<BmkgTembalangService>((ref) {
  return BmkgTembalangService();
});

final bmkgTembalangProvider = FutureProvider<BmkgTembalangSnapshot?>((
  ref,
) async {
  return ref.watch(bmkgTembalangServiceProvider).fetchTembalang();
});

final externalWeatherReferenceServiceProvider =
    Provider<ExternalWeatherReferenceService>((ref) {
      return ExternalWeatherReferenceService(
        bmkgService: ref.watch(bmkgTembalangServiceProvider),
        prefs: ref.watch(sharedPreferencesProvider),
      );
    });

/// Rujukan cuaca eksternal multi-sumber tangguh:
/// AccuWeather (opsional) -> BMKG RI Kel. Tembalang -> Open-Meteo -> On-Device AI.
final externalWeatherReferenceProvider =
    FutureProvider<ExternalWeatherReference>((ref) async {
      final settings = ref.watch(settingsControllerProvider);
      return ref
          .watch(externalWeatherReferenceServiceProvider)
          .fetchTembalangReference(
            accuWeatherApiKey: settings.accuWeatherApiKey,
            simulateAccuWeatherQuotaExceeded:
                settings.simulateAccuWeatherQuotaExceeded,
          );
    });

final mlModelInfoProvider = FutureProvider<MlModelInfo>((ref) async {
  return ref.watch(weatherMlPredictorProvider).getModelInfo();
});

final weatherRepositoryProvider = Provider<WeatherRepository>((ref) {
  final useMockData = ref.watch(
    settingsControllerProvider.select((s) => s.useMockData),
  );
  final mockFallback = MockWeatherRepository(
    prefs: ref.watch(sharedPreferencesProvider),
    scenario: ref.watch(mockScenarioProvider),
  );
  if (useMockData) {
    return mockFallback;
  }
  if (Env.useFirebase) {
    return FirebaseWeatherRepository(
      dio: ref.watch(dioProvider),
      databaseUrl: Env.firebaseDbUrl,
      fallback: mockFallback,
      mlPredictor: ref.watch(weatherMlPredictorProvider),
    );
  }
  return RemoteWeatherRepository(ref.watch(dioProvider));
});
