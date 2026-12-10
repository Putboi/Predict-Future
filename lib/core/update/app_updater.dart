import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../app/constants.dart';
import '../config/env.dart';

/// Metadata pembaruan aplikasi dari Firebase RTDB atau GitHub Releases.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.buildNumber,
    required this.apkUrl,
    required this.changelog,
    required this.forceUpdate,
    required this.source,
  });

  final String latestVersion;
  final int buildNumber;
  final String apkUrl;
  final String changelog;
  final bool forceUpdate;
  final String source;

  bool get isNewerThanCurrent {
    final cmp = compareSemver(latestVersion, AppConstants.appVersion);
    if (cmp > 0) return true;
    if (cmp == 0 && buildNumber > AppConstants.buildNumber) return true;
    return false;
  }

  static int compareSemver(String a, String b) {
    final pa = _parseVersion(a);
    final pb = _parseVersion(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  static List<int> _parseVersion(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final core = cleaned.split('+').first.split('-').first;
    final parts = core.split('.');
    return List<int>.generate(3, (i) {
      if (i >= parts.length) return 0;
      return int.tryParse(parts[i]) ?? 0;
    });
  }
}

enum ApkInstallResult {
  installerOpened,
  permissionRequired,
  unsupportedPlatform,
}

/// Layanan In-App Auto-Updater menggunakan Firebase RTDB (`/app_update.json`)
/// dengan fallback otomatis ke GitHub Releases API (`Putboi/Predict-Future`).
class AppUpdaterService {
  AppUpdaterService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 60),
            ),
          );

  static const _channel = MethodChannel('com.example.predict/updater');
  final Dio _dio;

  /// Cek apakah ada versi terbaru di Firebase RTDB atau GitHub Releases.
  Future<AppUpdateInfo?> checkForUpdate() async {
    final fromFirebase = await _fetchFromFirebase();
    if (fromFirebase != null && fromFirebase.apkUrl.isNotEmpty) {
      return fromFirebase;
    }
    return _fetchFromGitHubReleases();
  }

  Future<AppUpdateInfo?> _fetchFromFirebase() async {
    try {
      final base = Env.firebaseDbUrl.replaceAll(RegExp(r'/+$'), '');
      final resp = await _dio.get<dynamic>('$base/app_update.json');
      final data = resp.data;
      if (data is! Map<String, dynamic>) return null;

      final latestVersion = (data['latest_version'] as String? ?? '').trim();
      final apkUrl = (data['apk_url'] as String? ?? '').trim();
      if (latestVersion.isEmpty || apkUrl.isEmpty) return null;

      return AppUpdateInfo(
        latestVersion: latestVersion,
        buildNumber: (data['build_number'] as num?)?.toInt() ?? 0,
        apkUrl: apkUrl,
        changelog:
            (data['changelog'] as String?)?.trim() ??
            'Perbaikan performa dan pembaruan fitur terbaru.',
        forceUpdate: data['force_update'] as bool? ?? false,
        source: 'Firebase RTDB',
      );
    } catch (_) {
      return null;
    }
  }

  Future<AppUpdateInfo?> _fetchFromGitHubReleases() async {
    try {
      final resp = await _dio.get<dynamic>(
        'https://api.github.com/repos/${AppConstants.githubRepo}/releases/latest',
        options: Options(
          headers: const {'Accept': 'application/vnd.github+json'},
        ),
      );
      final data = resp.data;
      if (data is! Map<String, dynamic>) return null;

      final tag = (data['tag_name'] as String? ?? '').trim();
      final assets = data['assets'] as List<dynamic>? ?? const [];
      String apkUrl = '';
      for (final asset in assets) {
        if (asset is Map<String, dynamic>) {
          final name = (asset['name'] as String? ?? '').toLowerCase();
          if (name.endsWith('.apk')) {
            apkUrl = (asset['browser_download_url'] as String? ?? '').trim();
            break;
          }
        }
      }
      if (tag.isEmpty || apkUrl.isEmpty) return null;

      return AppUpdateInfo(
        latestVersion: tag.replaceFirst(RegExp(r'^[vV]'), ''),
        buildNumber: 0,
        apkUrl: apkUrl,
        changelog:
            (data['body'] as String?)?.trim().isNotEmpty == true
                ? (data['body'] as String).trim()
                : 'Pembaruan rilis terbaru dari GitHub.',
        forceUpdate: false,
        source: 'GitHub Releases',
      );
    } catch (_) {
      return null;
    }
  }

  /// Unduh APK dari GitHub Releases lalu buka installer Android otomatis.
  Future<ApkInstallResult> downloadAndInstall({
    required String apkUrl,
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) async {
    if (kIsWeb || !Platform.isAndroid) {
      return ApkInstallResult.unsupportedPlatform;
    }

    final cacheDir = await _channel.invokeMethod<String>('getCacheDir');
    if (cacheDir == null || cacheDir.isEmpty) {
      throw Exception('Direktori cache Android tidak tersedia.');
    }

    final filePath = '$cacheDir/predict_future_update.apk';
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
    }

    await _dio.download(
      apkUrl,
      filePath,
      cancelToken: cancelToken,
      onReceiveProgress: onProgress,
      options: Options(followRedirects: true, maxRedirects: 5),
    );

    final status = await _channel.invokeMethod<String>('installApk', {
      'filePath': filePath,
    });
    if (status == 'PERMISSION_REQUIRED') {
      return ApkInstallResult.permissionRequired;
    }
    return ApkInstallResult.installerOpened;
  }
}
