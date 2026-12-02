class AppConstants {
  const AppConstants._();

  static const String appName = 'CuacaKu IoT';
  static const String appVersion = '1.0.0';
  static const String defaultStationId = 'STN-001';
  static const double defaultLat = -6.9932;
  static const double defaultLng = 110.4203;
  static const Duration apiTimeout = Duration(seconds: 15);
  static const Duration alertCooldown = Duration(minutes: 30);
  static const Duration splashDuration = Duration(milliseconds: 1100);
}
