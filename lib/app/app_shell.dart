import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/alerts/presentation/alert_controller.dart';
import '../shared/widgets/app_bottom_nav.dart';

class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  final String currentLocation;
  final Widget child;

  int get _index {
    if (currentLocation.startsWith('/forecast')) return 1;
    if (currentLocation.startsWith('/charts')) return 2;
    if (currentLocation.startsWith('/settings')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(
      alertControllerProvider.select((state) => state.unreadCount),
    );
    return Scaffold(
      extendBody: true,
      body: child,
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
