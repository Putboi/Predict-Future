import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../app/constants.dart';
import '../../app/theme/app_radius.dart';
import 'app_updater.dart';

/// Dialog interaktif pembaruan aplikasi (download progress + auto-install APK).
Future<void> showAppUpdateDialog(
  BuildContext context, {
  required AppUpdateInfo updateInfo,
  required AppUpdaterService updater,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !updateInfo.forceUpdate,
    builder: (_) =>
        _AppUpdateDialog(updateInfo: updateInfo, updater: updater),
  );
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({
    required this.updateInfo,
    required this.updater,
  });

  final AppUpdateInfo updateInfo;
  final AppUpdaterService updater;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  bool _downloading = false;
  int _received = 0;
  int _total = 0;
  String? _statusMessage;
  String? _errorMessage;
  CancelToken? _cancelToken;

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _startUpdate() async {
    setState(() {
      _downloading = true;
      _received = 0;
      _total = 0;
      _errorMessage = null;
      _statusMessage = 'Menghubungkan ke server rilis...';
    });
    _cancelToken = CancelToken();

    try {
      final result = await widget.updater.downloadAndInstall(
        apkUrl: widget.updateInfo.apkUrl,
        cancelToken: _cancelToken,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
            _statusMessage = 'Mengunduh pembaruan APK...';
          });
        },
      );

      if (!mounted) return;
      switch (result) {
        case ApkInstallResult.installerOpened:
          setState(() {
            _downloading = false;
            _statusMessage =
                'Installer Android dibuka. Ketuk "Update / Install" untuk menyelesaikan.';
          });
        case ApkInstallResult.permissionRequired:
          setState(() {
            _downloading = false;
            _statusMessage =
                'Aktifkan izin "Install unknown apps" untuk ${AppConstants.appName}, lalu tekan Update Sekarang lagi.';
          });
        case ApkInstallResult.unsupportedPlatform:
          setState(() {
            _downloading = false;
            _errorMessage =
                'Auto-install APK hanya didukung pada perangkat Android.';
          });
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return;
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorMessage = 'Gagal mengunduh APK. Periksa koneksi internet Anda.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorMessage = 'Gagal memasang pembaruan: $e';
      });
    }
  }

  String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;

    return PopScope(
      canPop: !widget.updateInfo.forceUpdate && !_downloading,
      child: AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 40,
                height: 40,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pembaruan Tersedia',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'v${AppConstants.appVersion} → v${widget.updateInfo.latestVersion}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.6,
                ),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                widget.updateInfo.changelog,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
              ),
            ),
            if (_downloading) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: progress,
                borderRadius: BorderRadius.circular(99),
                minHeight: 7,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _statusMessage ?? 'Mengunduh...',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                  if (_total > 0)
                    Text(
                      '${_formatMb(_received)} / ${_formatMb(_total)} MB (${(progress! * 100).toStringAsFixed(0)}%)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ] else if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _statusMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (!widget.updateInfo.forceUpdate)
            TextButton(
              onPressed: () {
                _cancelToken?.cancel();
                Navigator.of(context).pop();
              },
              child: Text(_downloading ? 'Batal' : 'Nanti'),
            ),
          FilledButton.icon(
            onPressed: _downloading ? null : _startUpdate,
            icon: const Icon(Icons.system_update_rounded, size: 18),
            label: Text(_downloading ? 'Mengunduh...' : 'Update Sekarang'),
          ),
        ],
      ),
    );
  }
}
