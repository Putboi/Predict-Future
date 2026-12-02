import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../domain/weather_alert.dart';
import 'alert_controller.dart';

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  IconData _iconFor(AlertType type) {
    return switch (type) {
      AlertType.highTemperature => Icons.device_thermostat_rounded,
      AlertType.strongWind => Icons.air_rounded,
      AlertType.rain => Icons.umbrella_rounded,
      AlertType.pressureDrop => Icons.speed_rounded,
    };
  }

  Color _colorFor(AlertSeverity severity, ColorScheme scheme) {
    return switch (severity) {
      AlertSeverity.info => scheme.primary,
      AlertSeverity.warning => const Color(0xFFF57C00),
      AlertSeverity.danger => scheme.error,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(alertControllerProvider);
    final controller = ref.read(alertControllerProvider.notifier);
    final theme = Theme.of(context);
    final alerts = state.alerts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Peringatan'),
        actions: [
          if (alerts.any((a) => !a.isRead))
            IconButton(
              tooltip: 'Tandai semua dibaca',
              onPressed: controller.markAllRead,
              icon: const Icon(Icons.done_all_rounded),
            ),
          if (alerts.isNotEmpty)
            IconButton(
              tooltip: 'Hapus semua',
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Hapus semua peringatan?'),
                    content: const Text(
                      'Riwayat peringatan akan dihapus permanen.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text('Batal'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Hapus'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) await controller.clearAll();
              },
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: alerts.isEmpty
          ? const EmptyView(
              icon: Icons.notifications_none_rounded,
              title: 'Belum ada peringatan',
              message: 'Peringatan akan muncul otomatis saat sensor melewati ambang batas.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                16,
                12,
                16,
                AppSpacing.bottomNavClearance,
              ),
              itemCount: alerts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final alert = alerts[index];
                final color = _colorFor(alert.severity, theme.colorScheme);
                final brightness = theme.brightness;
                final card = GlassCard(
                  padding: EdgeInsets.zero,
                  blur: false,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    onTap: alert.isRead
                        ? null
                        : () => controller.markRead(alert.id),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: color, width: 4),
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 14, 6, 14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _iconFor(alert.type),
                              color: color,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        alert.title,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    if (!alert.isRead)
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.primary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  alert.message,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary(brightness),
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        alert.severity.label,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(color: color),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      relativeTime(alert.createdAt),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: AppColors.textSecondary(
                                              brightness,
                                            ),
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            onPressed: () => controller.delete(alert.id),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ),
                );

                return Dismissible(
                  key: ValueKey(alert.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    decoration: BoxDecoration(
                      color: AppColors.dangerOf(brightness),
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.white,
                    ),
                  ),
                  onDismissed: (_) {
                    controller.delete(alert.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Peringatan dihapus.'),
                        action: SnackBarAction(
                          label: 'Urungkan',
                          onPressed: () => controller.restore(alert),
                        ),
                      ),
                    );
                  },
                  child: card,
                );
              },
            ),
    );
  }
}
