import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/models/enums.dart';
import '../data/settings_repository.dart';
import '../domain/app_settings.dart';

final settingsControllerProvider =
    StateNotifierProvider<SettingsController, AppSettings>((ref) {
      final repository = ref.watch(settingsRepositoryProvider);
      return SettingsController(repository);
    });

class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._repository) : super(_repository.load());

  final SettingsRepository _repository;

  Future<void> _persist(AppSettings next) async {
    state = next;
    await _repository.save(next);
  }

  Future<void> setTemperatureUnit(TemperatureUnit unit) =>
      _persist(state.copyWith(temperatureUnit: unit));

  Future<void> setWindUnit(WindUnit unit) =>
      _persist(state.copyWith(windUnit: unit));

  Future<void> setPressureUnit(PressureUnit unit) =>
      _persist(state.copyWith(pressureUnit: unit));

  Future<void> setThemeMode(ThemeMode mode) =>
      _persist(state.copyWith(themeMode: mode));

  Future<void> setNotificationsEnabled(bool enabled) =>
      _persist(state.copyWith(notificationsEnabled: enabled));

  Future<void> selectStation(String stationId) =>
      _persist(state.copyWith(selectedStationId: stationId));

  Future<void> setRefreshInterval(int seconds) =>
      _persist(state.copyWith(refreshIntervalSec: seconds));

  Future<void> setUseMockData(bool useMock) =>
      _persist(state.copyWith(useMockData: useMock));

  Future<void> setAccuWeatherApiKey(String apiKey) =>
      _persist(state.copyWith(accuWeatherApiKey: apiKey.trim()));

  Future<void> setSimulateAccuWeatherQuotaExceeded(bool simulate) =>
      _persist(state.copyWith(simulateAccuWeatherQuotaExceeded: simulate));
}
