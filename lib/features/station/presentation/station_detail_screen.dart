import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/geo.dart';
import '../../../shared/providers/weather_providers.dart';
import '../../../shared/widgets/state_views.dart';
import '../../settings/presentation/settings_controller.dart';

class StationDetailScreen extends ConsumerWidget {
  const StationDetailScreen({super.key, required this.stationId});

  final String stationId;

  static const _sensors = [
    ('DHT21 / DHT22', 'Suhu & kelembapan'),
    ('BMP280', 'Tekanan udara'),
    ('Anemometer', 'Kecepatan angin'),
    ('LDR + resistor 10 kΩ', 'Intensitas cahaya'),
    ('FC-37 / YL-83', 'Deteksi hujan'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stationAsync = ref.watch(stationDetailProvider(stationId));
    final selectedId = ref.watch(
      settingsControllerProvider.select((s) => s.selectedStationId),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Stasiun')),
      body: stationAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              SkeletonBox(height: 180, borderRadius: 20),
              SizedBox(height: 16),
              SkeletonBox(height: 200, borderRadius: 20),
            ],
          ),
        ),
        error: (error, _) => ErrorView(
          message: friendlyErrorMessage(error),
          onRetry: () => ref.invalidate(stationDetailProvider(stationId)),
        ),
        data: (station) {
          final online = station.isOnline;
          final statusColor = online
              ? const Color(0xFF2E7D32)
              : const Color(0xFFC62828);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              Icons.sensors_rounded,
                              color: theme.colorScheme.onPrimaryContainer,
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  station.name,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: statusColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      online
                                          ? 'Online - mengirim data'
                                          : 'Offline',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: statusColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _InfoRow(
                        icon: Icons.location_on_outlined,
                        label: 'Koordinat',
                        value:
                            '${station.lat.toStringAsFixed(4)}, ${station.lng.toStringAsFixed(4)}',
                      ),
                      _InfoRow(
                        icon: Icons.near_me_outlined,
                        label: 'Jarak dari Anda',
                        value: formatDistance(station.distanceKm),
                      ),
                      _InfoRow(
                        icon: Icons.schedule_rounded,
                        label: 'Data terakhir',
                        value: station.lastSeenAt == null
                            ? '-'
                            : relativeTime(station.lastSeenAt!),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: selectedId == station.id
                            ? null
                            : () async {
                                await ref
                                    .read(settingsControllerProvider.notifier)
                                    .selectStation(station.id);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${station.name} dijadikan stasiun aktif.',
                                    ),
                                  ),
                                );
                                context.go('/home');
                              },
                        icon: Icon(
                          selectedId == station.id
                              ? Icons.check_circle_rounded
                              : Icons.push_pin_outlined,
                        ),
                        label: Text(
                          selectedId == station.id
                              ? 'Stasiun Aktif'
                              : 'Jadikan Stasiun Aktif',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Perangkat Sensor',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < _sensors.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.memory_rounded),
                        title: Text(_sensors[i].$1),
                        subtitle: Text(_sensors[i].$2),
                        trailing: const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.wifi_rounded),
                  title: const Text('Konektivitas'),
                  subtitle: const Text(
                    'ESP32 terhubung Wi-Fi dan mengirim data ke backend setiap 10-60 detik.',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
