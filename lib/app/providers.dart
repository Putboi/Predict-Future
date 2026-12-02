import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/env.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/settings/data/settings_repository.dart';
import '../shared/data/mock_weather_repository.dart';
import '../shared/data/remote_weather_repository.dart';
import '../shared/data/weather_cache.dart';
import '../shared/data/weather_repository.dart';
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

final weatherRepositoryProvider = Provider<WeatherRepository>((ref) {
  if (Env.useMock) {
    return MockWeatherRepository(
      prefs: ref.watch(sharedPreferencesProvider),
      scenario: ref.watch(mockScenarioProvider),
    );
  }
  return RemoteWeatherRepository(ref.watch(dioProvider));
});
