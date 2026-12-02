import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/current_weather.dart';

class WeatherCache {
  WeatherCache(this._prefs);

  final SharedPreferences _prefs;

  String _currentKey(String stationId) => 'cache_current_$stationId';

  CurrentWeather? loadCurrent(String stationId) {
    final raw = _prefs.getString(_currentKey(stationId));
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CurrentWeather.fromJson(decoded).copyWith(isOnline: false);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveCurrent(CurrentWeather weather) async {
    await _prefs.setString(
      _currentKey(weather.stationId),
      jsonEncode(weather.toJson()),
    );
  }

  Map<String, dynamic>? loadJson(String key) {
    final raw = _prefs.getString('cache_$key');
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return null;
    }
    return null;
  }

  List<dynamic>? loadJsonList(String key) {
    final raw = _prefs.getString('cache_$key');
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded;
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveJson(String key, Map<String, dynamic> value) async {
    await _prefs.setString('cache_$key', jsonEncode(value));
  }

  Future<void> saveJsonList(String key, List<dynamic> value) async {
    await _prefs.setString('cache_$key', jsonEncode(value));
  }
}
