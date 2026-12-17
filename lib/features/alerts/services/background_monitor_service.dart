import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/config/env.dart';
import '../domain/alert_thresholds.dart';

/// Bridge ke Android Native Foreground Service (`WeatherMonitorService.kt`)
/// agar notifikasi peringatan cuaca tetap muncul walau aplikasi ditutup /
/// di-swipe dari Recent Apps maupun setelah HP di-restart.
class BackgroundMonitorService {
  const BackgroundMonitorService();

  static const _channel = MethodChannel('com.example.predict/background_monitor');

  bool get _isSupported => !kIsWeb && Platform.isAndroid;

  Future<void> syncConfig({
    required bool enabled,
    required String stationId,
    required AlertThresholds thresholds,
  }) async {
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod<bool>('syncConfig', {
        'enabled': enabled,
        'firebaseUrl': Env.firebaseDbUrl,
        'stationId': stationId,
        'tempHighC': thresholds.tempHighC,
        'windHighMs': thresholds.windHighMs,
        'rainAlertEnabled': thresholds.rainAlertEnabled,
        'pressureDropHpa': thresholds.pressureDropHpa,
      });
    } on MissingPluginException {
      // Aman di lingkungan unit test / non-Android.
    } catch (_) {
      // Kegagalan background service tidak boleh mengganggu UI utama.
    }
  }

  /// Jadwalkan tes notifikasi latar belakang (default tunda 8 detik) agar
  /// pengguna dapat menutup aplikasi lalu melihat notifikasi tetap muncul.
  Future<bool> scheduleTestAlert({int delaySeconds = 8}) async {
    if (!_isSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('scheduleTestAlert', {
        'delaySeconds': delaySeconds,
      });
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isRunning() async {
    if (!_isSupported) return false;
    try {
      final running = await _channel.invokeMethod<bool>('isRunning');
      return running ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
