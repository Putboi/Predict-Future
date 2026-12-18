import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/constants.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/env.dart';
import '../../../core/update/update_dialog.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/providers/weather_providers.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../alerts/presentation/alert_controller.dart';
import '../../auth/presentation/auth_controller.dart';
import 'settings_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final unread = ref.watch(
      alertControllerProvider.select((state) => state.unreadCount),
    );
    final modelInfoAsync = ref.watch(mlModelInfoProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          16,
          4,
          16,
          AppSpacing.bottomNavClearance,
        ),
        children: [
          GlassCard(
            padding: const EdgeInsets.all(14),
            blur: false,
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppConstants.appName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        settings.useMockData
                            ? 'Mode Simulasi Lokal • ${settings.selectedStationId}'
                            : 'Terhubung Live ESP32 • ${settings.selectedStationId}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'v${AppConstants.appVersion}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Satuan',
            icon: Icons.straighten_rounded,
            child: Column(
              children: [
                _DropdownTile<TemperatureUnit>(
                  icon: Icons.thermostat_rounded,
                  label: 'Suhu',
                  value: settings.temperatureUnit,
                  items: TemperatureUnit.values,
                  itemLabel: (e) => e.label,
                  shortLabel: (e) => e.symbol,
                  onChanged: (value) => controller.setTemperatureUnit(value!),
                ),
                const Divider(height: 1),
                _DropdownTile<WindUnit>(
                  icon: Icons.air_rounded,
                  label: 'Kecepatan angin',
                  value: settings.windUnit,
                  items: WindUnit.values,
                  itemLabel: (e) => e.label,
                  shortLabel: (e) => e.symbol,
                  onChanged: (value) => controller.setWindUnit(value!),
                ),
                const Divider(height: 1),
                _DropdownTile<PressureUnit>(
                  icon: Icons.speed_rounded,
                  label: 'Tekanan udara',
                  value: settings.pressureUnit,
                  items: PressureUnit.values,
                  itemLabel: (e) => e.label,
                  shortLabel: (e) => e.symbol,
                  onChanged: (value) => controller.setPressureUnit(value!),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Tampilan',
            icon: Icons.palette_outlined,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tema aplikasi',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('Sistem'),
                            icon: Icon(Icons.brightness_auto_rounded),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Terang'),
                            icon: Icon(Icons.light_mode_outlined),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Gelap'),
                            icon: Icon(Icons.dark_mode_outlined),
                          ),
                        ],
                        selected: {settings.themeMode},
                        onSelectionChanged: (selection) =>
                            controller.setThemeMode(selection.first),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                _DropdownTile<int>(
                  icon: Icons.timer_outlined,
                  label: 'Interval refresh',
                  value: [5, 15, 30, 60].contains(settings.refreshIntervalSec)
                      ? settings.refreshIntervalSec
                      : 5,
                  items: const [5, 15, 30, 60],
                  itemLabel: (e) => e == 5 ? '5 detik (Live)' : '$e detik',
                  shortLabel: (e) => e == 5 ? '5d Live' : '${e}d',
                  onChanged: (value) => controller.setRefreshInterval(value!),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Notifikasi & Peringatan',
            icon: Icons.notifications_outlined,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Notifikasi latar belakang (24 jam)'),
                  subtitle: const Text(
                    'Tetap memantau ESP32 & kirim peringatan walau aplikasi ditutup',
                  ),
                  value: settings.notificationsEnabled,
                  onChanged: (value) async {
                    await controller.setNotificationsEnabled(value);
                    var granted = true;
                    if (value) {
                      granted = await ref
                          .read(notificationServiceProvider)
                          .requestPermission();
                      if (!granted && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Izin notifikasi belum diberikan. Aktifkan lewat pengaturan sistem.',
                            ),
                          ),
                        );
                      }
                    }
                    final thresholds = ref
                        .read(alertControllerProvider)
                        .thresholds;
                    await ref
                        .read(backgroundMonitorServiceProvider)
                        .syncConfig(
                          enabled: value && !settings.useMockData,
                          stationId: settings.selectedStationId,
                          thresholds: thresholds,
                        );
                    if (value && granted && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Pemantauan latar belakang aktif! Notifikasi tetap muncul walau aplikasi ditutup.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notification_add_outlined),
                  title: const Text('Tes notifikasi latar belakang'),
                  subtitle: const Text(
                    'Tunda 8 detik — tutup aplikasi sekarang untuk menguji',
                  ),
                  trailing: const Icon(Icons.send_rounded, size: 18),
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await ref
                        .read(notificationServiceProvider)
                        .requestPermission();
                    final thresholds = ref
                        .read(alertControllerProvider)
                        .thresholds;
                    final bg = ref.read(backgroundMonitorServiceProvider);
                    await bg.syncConfig(
                      enabled: true,
                      stationId: settings.selectedStationId,
                      thresholds: thresholds,
                    );
                    final scheduled = await bg.scheduleTestAlert(
                      delaySeconds: 8,
                    );
                    if (!context.mounted) return;
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          scheduled
                              ? 'Tes notifikasi dijadwalkan (8 detik)! Silakan tutup aplikasi sekarang untuk melihat notifikasi muncul di latar belakang.'
                              : 'Fitur pemantauan latar belakang hanya tersedia di perangkat Android.',
                        ),
                        duration: const Duration(seconds: 5),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.tune_rounded),
                  title: const Text('Ambang batas'),
                  subtitle: const Text(
                    'Atur batas suhu, angin, hujan, tekanan',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/thresholds'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Badge(
                    isLabelVisible: unread > 0,
                    label: Text('$unread'),
                    child: const Icon(Icons.history_rounded),
                  ),
                  title: const Text('Riwayat peringatan'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/alerts'),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Sumber Data & Demo',
            icon: Icons.cloud_sync_rounded,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    settings.useMockData
                        ? Icons.science_outlined
                        : Icons.sensors_rounded,
                  ),
                  title: Text(
                    settings.useMockData
                        ? 'Mode Mock (Simulasi Lokal)'
                        : 'Live ESP32 (Firebase RTDB)',
                  ),
                  subtitle: Text(
                    settings.useMockData
                        ? 'Data cuaca disimulasikan lokal tanpa internet'
                        : 'Membaca data sensor live dari Firebase + prediksi GBDT',
                  ),
                  value: !settings.useMockData,
                  onChanged: (liveEnabled) async {
                    await controller.setUseMockData(!liveEnabled);
                    final stationId = settings.selectedStationId;
                    final thresholds = ref
                        .read(alertControllerProvider)
                        .thresholds;
                    await ref
                        .read(backgroundMonitorServiceProvider)
                        .syncConfig(
                          enabled: settings.notificationsEnabled && liveEnabled,
                          stationId: stationId,
                          thresholds: thresholds,
                        );
                    ref.invalidate(currentWeatherProvider(stationId));
                    ref.invalidate(
                      hourlyForecastProvider((stationId: stationId, hours: 24)),
                    );
                    ref.invalidate(
                      hourlyForecastProvider((stationId: stationId, hours: 48)),
                    );
                    ref.invalidate(
                      dailyForecastProvider((stationId: stationId, days: 7)),
                    );
                    ref.invalidate(selectedStationProvider);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            liveEnabled
                                ? 'Beralih ke Live ESP32 (Firebase RTDB).'
                                : 'Beralih ke Mode Mock untuk demo lokal.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                if (settings.useMockData) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.cloud_off_outlined),
                    title: const Text('Simulasi kondisi stasiun'),
                    subtitle: const Text(
                      'Uji tampilan offline dan error saat presentasi',
                    ),
                    trailing: DropdownButton<MockScenario>(
                      value: ref.watch(mockScenarioProvider),
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final scenario in MockScenario.values)
                          DropdownMenuItem(
                            value: scenario,
                            child: Text(scenario.label),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          ref.read(mockScenarioProvider.notifier).state = value;
                          final stationId = ref
                              .read(settingsControllerProvider)
                              .selectedStationId;
                          ref.invalidate(currentWeatherProvider(stationId));
                        }
                      },
                    ),
                  ),
                ] else ...[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.link_rounded,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            Env.firebaseDbUrl,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          _Section(
            title: 'Dataset & Model AI',
            icon: Icons.storage_rounded,
            child: modelInfoAsync.when(
              data: (info) => Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.psychology_rounded),
                    title: Text(
                      info.algorithm,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${info.datasetLocation}\n'
                      '${info.datasetRange} • ${info.hourlyRows} baris/jam • '
                      'Hujan ${(info.avgRainAccuracy * 100).toStringAsFixed(1)}% (AUC ${info.avgRainRocAuc.toStringAsFixed(3)})',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/about'),
                  ),
                  if (info.sources.isNotEmpty) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sumber Dataset Pendukung:',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final src in info.sources)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 14,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${src.name} (${src.range})',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      settings.accuWeatherApiKey.isNotEmpty
                          ? Icons.wb_sunny_rounded
                          : Icons.shield_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text('API Key AccuWeather (Opsional)'),
                    subtitle: Text(
                      settings.accuWeatherApiKey.isEmpty
                          ? 'Kosong — otomatis pakai BMKG RI & Open-Meteo (100% gratis)'
                          : 'Terpasang (${settings.accuWeatherApiKey.length} karakter) • Auto-fallback BMKG RI siaga',
                    ),
                    trailing: const Icon(Icons.edit_outlined, size: 18),
                    onTap: () async {
                      final textCtrl = TextEditingController(
                        text: settings.accuWeatherApiKey,
                      );
                      final saved = await showDialog<String>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('API Key AccuWeather (Opsional)'),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Opsional untuk rujukan pembanding AccuWeather Tembalang. '
                                'Jika dikosongkan atau kuota gratisnya habis (50 req/hari), '
                                'aplikasi tetap berjalan normal dengan BMKG RI, Open-Meteo, '
                                'dan Model AI On-Device.',
                                style: TextStyle(fontSize: 12.5, height: 1.45),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: textCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'AccuWeather API Key',
                                  hintText: 'Biarkan kosong untuk mode tanpa API',
                                  border: OutlineInputBorder(),
                                ),
                                autocorrect: false,
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(''),
                              child: const Text('Kosongkan'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              child: const Text('Batal'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(
                                dialogContext,
                              ).pop(textCtrl.text.trim()),
                              child: const Text('Simpan'),
                            ),
                          ],
                        ),
                      );
                      textCtrl.dispose();
                      if (saved == null) return;
                      await controller.setAccuWeatherApiKey(saved);
                      ref.invalidate(externalWeatherReferenceProvider);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              saved.isEmpty
                                  ? 'AccuWeather dinonaktifkan — rujukan otomatis memakai BMKG RI Tembalang.'
                                  : 'API key AccuWeather disimpan dengan auto-fallback BMKG RI aktif.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.swap_horiz_rounded),
                    title: const Text('Simulasi kuota AccuWeather habis'),
                    subtitle: const Text(
                      'Uji demo failover otomatis ke BMKG RI & Model Lokal tanpa gangguan',
                    ),
                    value: settings.simulateAccuWeatherQuotaExceeded,
                    onChanged: (value) async {
                      await controller.setSimulateAccuWeatherQuotaExceeded(
                        value,
                      );
                      ref.invalidate(externalWeatherReferenceProvider);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              value
                                  ? 'Simulasi kuota AccuWeather habis aktif — buka tab Prakiraan untuk melihat auto-fallback ke BMKG RI.'
                                  : 'Simulasi kuota AccuWeather habis dimatikan.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: LinearProgressIndicator(),
              ),
              error: (_, _) => ListTile(
                leading: const Icon(Icons.psychology_rounded),
                title: const Text('Hybrid Linear-Boosted GBDT'),
                subtitle: const Text(
                  'Tembalang, Semarang (BMKG WMO 96839 + Open-Meteo 214 m • Gratis tanpa API)',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/about'),
              ),
            ),
          ),
          _Section(
            title: 'Tentang & Pembaruan',
            icon: Icons.info_outline_rounded,
            child: Column(
              children: [
                ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 28,
                      height: 28,
                      fit: BoxFit.cover,
                    ),
                  ),
                  title: const Text(AppConstants.appName),
                  subtitle: const Text('Versi ${AppConstants.appVersion}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/about'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.system_update_rounded),
                  title: const Text('Cek pembaruan aplikasi'),
                  subtitle: const Text(
                    'Auto-update via Firebase & GitHub Releases',
                  ),
                  trailing: const Icon(Icons.refresh_rounded),
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Mengecek pembaruan terbaru...'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                    final updater = ref.read(appUpdaterServiceProvider);
                    final info = await updater.checkForUpdate();
                    if (!context.mounted) return;
                    if (info != null && info.isNewerThanCurrent) {
                      await showAppUpdateDialog(
                        context,
                        updateInfo: info,
                        updater: updater,
                      );
                    } else {
                      messenger.hideCurrentSnackBar();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            '${AppConstants.appName} sudah versi terbaru (v${AppConstants.appVersion}).',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Keluar dari Aplikasi'),
                  content: const Text(
                    'Yakin ingin keluar dan kembali ke halaman awal?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: const Text('Batal'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: const Text('Keluar'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              await ref.read(authControllerProvider.notifier).logout();
              if (context.mounted) context.go('/onboarding');
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Keluar'),
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(
                color: theme.colorScheme.error.withValues(alpha: 0.45),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Row(
              children: [
                Icon(icon, size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          GlassCard(padding: EdgeInsets.zero, blur: false, child: child),
        ],
      ),
    );
  }
}

class _DropdownTile<T> extends StatelessWidget {
  const _DropdownTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
    this.shortLabel,
  });

  final IconData icon;
  final String label;
  final T value;
  final List<T> items;
  final String Function(T value) itemLabel;
  final String Function(T value)? shortLabel;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pillText = shortLabel != null ? shortLabel!(value) : itemLabel(value);

    return PopupMenuButton<T>(
      initialValue: value,
      onSelected: onChanged,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (context) => [
        for (final item in items)
          PopupMenuItem<T>(
            value: item,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    itemLabel(item),
                    style: TextStyle(
                      fontWeight: item == value
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: item == value ? theme.colorScheme.primary : null,
                    ),
                  ),
                ),
                if (item == value) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                ],
              ],
            ),
          ),
      ],
      child: ListTile(
        leading: Icon(icon),
        title: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          itemLabel(value),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                pillText,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
