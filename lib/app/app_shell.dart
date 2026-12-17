import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/update/update_dialog.dart';
import '../features/alerts/presentation/alert_controller.dart';
import '../features/settings/presentation/settings_controller.dart';
import '../shared/widgets/app_bottom_nav.dart';
import 'providers.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  final String currentLocation;
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static bool _checkedUpdateThisSession = false;

  @override
  void initState() {
    super.initState();
    if (!_checkedUpdateThisSession) {
      _checkedUpdateThisSession = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncBackgroundMonitor();
        _checkForUpdateSilently();
      });
    }
  }

  Future<void> _syncBackgroundMonitor() async {
    try {
      final settings = ref.read(settingsControllerProvider);
      final thresholds = ref.read(alertControllerProvider).thresholds;
      if (settings.notificationsEnabled && !settings.useMockData) {
        await ref.read(notificationServiceProvider).requestPermission();
      }
      await ref
          .read(backgroundMonitorServiceProvider)
          .syncConfig(
            enabled: settings.notificationsEnabled && !settings.useMockData,
            stationId: settings.selectedStationId,
            thresholds: thresholds,
          );
    } catch (_) {
      // Abaikan di platform non-Android atau saat pengujian.
    }
  }

  Future<void> _checkForUpdateSilently() async {
    try {
      final updater = ref.read(appUpdaterServiceProvider);
      final info = await updater.checkForUpdate();
      if (!mounted || info == null || !info.isNewerThanCurrent) return;
      await showAppUpdateDialog(context, updateInfo: info, updater: updater);
    } catch (_) {
      // Silent: jangan ganggu pengguna jika offline saat cek update.
    }
  }

  int get _index {
    if (widget.currentLocation.startsWith('/forecast')) return 1;
    if (widget.currentLocation.startsWith('/charts')) return 2;
    if (widget.currentLocation.startsWith('/settings')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(
      alertControllerProvider.select((state) => state.unreadCount),
    );
    return Scaffold(
      extendBody: true,
      body: widget.child,
      bottomNavigationBar: AppBottomNav(
        selectedIndex: _index,
        onSelected: (index) {
          switch (index) {
            case 0:
              context.go('/home');
              return;
            case 1:
              context.go('/forecast');
              return;
            case 2:
              context.go('/charts');
              return;
            case 3:
              context.go('/settings');
              return;
          }
        },
        items: [
          const AppBottomNavItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: 'Beranda',
          ),
          const AppBottomNavItem(
            icon: Icons.calendar_month_outlined,
            selectedIcon: Icons.calendar_month_rounded,
            label: 'Prakiraan',
          ),
          const AppBottomNavItem(
            icon: Icons.show_chart_outlined,
            selectedIcon: Icons.show_chart_rounded,
            label: 'Grafik',
          ),
          AppBottomNavItem(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings_rounded,
            label: 'Pengaturan',
            badgeCount: unread,
          ),
        ],
      ),
    );
  }
}
