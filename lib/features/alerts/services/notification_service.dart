import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../domain/weather_alert.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _permissionRequested = false;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwin = DarwinInitializationSettings();
      const linux = LinuxInitializationSettings(defaultActionName: 'Buka');
      const settings = InitializationSettings(
        android: android,
        iOS: darwin,
        macOS: darwin,
        linux: linux,
      );
      await _plugin.initialize(settings);
      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    await init();
    try {
      if (Platform.isAndroid) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.requestNotificationsPermission() ?? false;
      }
      if (Platform.isIOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        return await ios?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
    } catch (_) {
      return false;
    }
    return true;
  }

  Future<void> showAlert(WeatherAlert alert) async {
    await init();
    if (!_initialized) return;
    if (!_permissionRequested) {
      _permissionRequested = true;
      await requestPermission();
    }
    try {
      const androidDetails = AndroidNotificationDetails(
        'cuacaku_alerts',
        'Peringatan Cuaca',
        channelDescription:
            'Pemberitahuan ketika ambang batas sensor terlewati',
        importance: Importance.high,
        priority: Priority.high,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
        linux: LinuxNotificationDetails(),
      );
      await _plugin.show(
        alert.id.hashCode & 0x7fffffff,
        alert.title,
        alert.message,
        details,
        payload: alert.stationId,
      );
    } catch (_) {
      // Notification failures must never crash the app.
    }
  }
}
