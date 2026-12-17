import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/constants.dart';
import '../../../app/providers.dart';
import '../../../shared/models/current_weather.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/alert_thresholds.dart';
import '../domain/weather_alert.dart';
import '../services/alert_engine.dart';
import '../services/background_monitor_service.dart';
import '../services/notification_service.dart';

class AlertState {
  const AlertState({
    this.alerts = const [],
    this.thresholds = const AlertThresholds(),
  });

  final List<WeatherAlert> alerts;
  final AlertThresholds thresholds;

  int get unreadCount => alerts.where((a) => !a.isRead).length;

  AlertState copyWith({
    List<WeatherAlert>? alerts,
    AlertThresholds? thresholds,
  }) {
    return AlertState(
      alerts: alerts ?? this.alerts,
      thresholds: thresholds ?? this.thresholds,
    );
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

final alertEngineProvider = Provider<AlertEngine>((ref) => const AlertEngine());

final alertControllerProvider =
    StateNotifierProvider<AlertController, AlertState>((ref) {
      return AlertController(
        ref.watch(sharedPreferencesProvider),
        ref.watch(notificationServiceProvider),
        ref.watch(alertEngineProvider),
        ref.watch(backgroundMonitorServiceProvider),
        ref,
      );
    });

class AlertController extends StateNotifier<AlertState> {
  AlertController(
    this._prefs,
    this._notifications,
    this._engine,
    this._bgMonitor,
    this._ref,
  ) : super(const AlertState()) {
    _restore();
  }

  final SharedPreferences _prefs;
  final NotificationService _notifications;
  final AlertEngine _engine;
  final BackgroundMonitorService _bgMonitor;
  final Ref _ref;

  static const String _alertsKey = 'alert_history';
  static const String _thresholdsKey = 'alert_thresholds';

  void _restore() {
    final alerts = <WeatherAlert>[];
    final rawAlerts = _prefs.getString(_alertsKey);
    if (rawAlerts != null) {
      try {
        final decoded = jsonDecode(rawAlerts);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              alerts.add(WeatherAlert.fromJson(item));
            }
          }
        }
      } catch (_) {
        // Ignore corrupt cache.
      }
    }
    var thresholds = const AlertThresholds();
    final rawThresholds = _prefs.getString(_thresholdsKey);
    if (rawThresholds != null) {
      try {
        final decoded = jsonDecode(rawThresholds);
        if (decoded is Map<String, dynamic>) {
          thresholds = AlertThresholds.fromJson(decoded);
        }
      } catch (_) {
        // Ignore corrupt cache.
      }
    }
    alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = AlertState(alerts: alerts, thresholds: thresholds);
  }

  Future<void> _persistAlerts() async {
    await _prefs.setString(
      _alertsKey,
      jsonEncode(state.alerts.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> processWeather(
    CurrentWeather weather, {
    bool notificationsEnabled = true,
    double? pressureDropHpa,
  }) async {
    if (!weather.isOnline) return;
    final evaluations = _engine.evaluate(
      weather: weather,
      thresholds: state.thresholds,
      pressureDropHpa: pressureDropHpa,
    );
    if (evaluations.isEmpty) return;

    final now = DateTime.now();
    final added = <WeatherAlert>[];
    for (final evaluation in evaluations) {
      final recent = state.alerts.any(
        (alert) =>
            alert.type == evaluation.type &&
            now.difference(alert.createdAt) < AppConstants.alertCooldown,
      );
      if (recent) continue;

      final alert = evaluation.toAlert(weather.stationId);
      final exists = state.alerts.any((a) => a.id == alert.id);
      if (!exists) added.add(alert);
    }

    if (added.isEmpty) return;
    state = state.copyWith(alerts: [...added, ...state.alerts]);
    await _persistAlerts();

    if (notificationsEnabled) {
      for (final alert in added) {
        await _notifications.showAlert(alert);
      }
    }
  }

  Future<void> updateThresholds(AlertThresholds thresholds) async {
    state = state.copyWith(thresholds: thresholds);
    await _prefs.setString(_thresholdsKey, jsonEncode(thresholds.toJson()));
    final settings = _ref.read(settingsControllerProvider);
    await _bgMonitor.syncConfig(
      enabled: settings.notificationsEnabled && !settings.useMockData,
      stationId: settings.selectedStationId,
      thresholds: thresholds,
    );
  }

  Future<void> markRead(String id) async {
    state = state.copyWith(
      alerts: [
        for (final alert in state.alerts)
          if (alert.id == id) alert.copyWith(isRead: true) else alert,
      ],
    );
    await _persistAlerts();
  }

  Future<void> markAllRead() async {
    state = state.copyWith(
      alerts: [for (final alert in state.alerts) alert.copyWith(isRead: true)],
    );
    await _persistAlerts();
  }

  Future<void> delete(String id) async {
    state = state.copyWith(
      alerts: state.alerts.where((alert) => alert.id != id).toList(),
    );
    await _persistAlerts();
  }

  Future<void> restore(WeatherAlert alert) async {
    if (state.alerts.any((item) => item.id == alert.id)) return;
    final alerts = [...state.alerts, alert]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = state.copyWith(alerts: alerts);
    await _persistAlerts();
  }

  Future<void> clearAll() async {
    state = state.copyWith(alerts: const []);
    await _persistAlerts();
  }
}
