class AppConstants {
  const AppConstants._();

  static const String appName = 'Predict Future';
  static const String appTagline = 'IoT & AI Weather Intelligence';
  static const String appVersion = '1.2.0';
  static const int buildNumber = 4;
  static const String githubRepo = 'Putboi/Predict-Future';
  static const String defaultStationId = 'STN-001';
  static const double defaultLat = -6.9932;
  static const double defaultLng = 110.4203;
  static const Duration apiTimeout = Duration(seconds: 15);
  static const Duration alertCooldown = Duration(minutes: 30);
  static const Duration splashDuration = Duration(milliseconds: 3600);
}
