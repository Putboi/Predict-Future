import 'package:flutter/material.dart';

import '../../../app/constants.dart';
import '../../../core/config/env.dart';
import '../../../shared/models/enums.dart';

class AppSettings {
  const AppSettings({
    this.temperatureUnit = TemperatureUnit.celsius,
    this.windUnit = WindUnit.metersPerSecond,
    this.pressureUnit = PressureUnit.hectopascal,
    this.themeMode = ThemeMode.system,
    this.notificationsEnabled = true,
    this.selectedStationId = AppConstants.defaultStationId,
    this.refreshIntervalSec = 5,
    this.useMockData = Env.useMock,
    this.accuWeatherApiKey = '',
    this.simulateAccuWeatherQuotaExceeded = false,
  });

  final TemperatureUnit temperatureUnit;
  final WindUnit windUnit;
  final PressureUnit pressureUnit;
  final ThemeMode themeMode;
  final bool notificationsEnabled;
  final String selectedStationId;
  final int refreshIntervalSec;
  final bool useMockData;
  final String accuWeatherApiKey;
  final bool simulateAccuWeatherQuotaExceeded;

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      temperatureUnit: TemperatureUnit.fromName(
        json['temperature_unit'] as String?,
      ),
      windUnit: WindUnit.fromName(json['wind_unit'] as String?),
      pressureUnit: PressureUnit.fromName(json['pressure_unit'] as String?),
      themeMode: switch (json['theme_mode']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      notificationsEnabled: json['notifications_enabled'] as bool? ?? true,
      selectedStationId:
          json['selected_station_id'] as String? ??
          AppConstants.defaultStationId,
      refreshIntervalSec: (json['refresh_interval_sec'] as num?)?.toInt() ?? 5,
      useMockData: json['use_mock_data'] as bool? ?? Env.useMock,
      accuWeatherApiKey: json['accuweather_api_key'] as String? ?? '',
      simulateAccuWeatherQuotaExceeded:
          json['simulate_accuweather_quota_exceeded'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'temperature_unit': temperatureUnit.name,
    'wind_unit': windUnit.name,
    'pressure_unit': pressureUnit.name,
    'theme_mode': themeMode.name,
    'notifications_enabled': notificationsEnabled,
    'selected_station_id': selectedStationId,
    'refresh_interval_sec': refreshIntervalSec,
    'use_mock_data': useMockData,
    'accuweather_api_key': accuWeatherApiKey,
    'simulate_accuweather_quota_exceeded': simulateAccuWeatherQuotaExceeded,
  };

  AppSettings copyWith({
    TemperatureUnit? temperatureUnit,
    WindUnit? windUnit,
    PressureUnit? pressureUnit,
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    String? selectedStationId,
    int? refreshIntervalSec,
    bool? useMockData,
    String? accuWeatherApiKey,
    bool? simulateAccuWeatherQuotaExceeded,
  }) {
    return AppSettings(
      temperatureUnit: temperatureUnit ?? this.temperatureUnit,
      windUnit: windUnit ?? this.windUnit,
      pressureUnit: pressureUnit ?? this.pressureUnit,
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      selectedStationId: selectedStationId ?? this.selectedStationId,
      refreshIntervalSec: refreshIntervalSec ?? this.refreshIntervalSec,
      useMockData: useMockData ?? this.useMockData,
      accuWeatherApiKey: accuWeatherApiKey ?? this.accuWeatherApiKey,
      simulateAccuWeatherQuotaExceeded:
          simulateAccuWeatherQuotaExceeded ??
          this.simulateAccuWeatherQuotaExceeded,
    );
  }
}
