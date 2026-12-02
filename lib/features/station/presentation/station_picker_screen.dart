import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/geo.dart';
import '../../../shared/models/station.dart';
import '../../../shared/providers/weather_providers.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../settings/presentation/settings_controller.dart';

class StationPickerScreen extends ConsumerStatefulWidget {
  const StationPickerScreen({super.key});

  @override
  ConsumerState<StationPickerScreen> createState() =>
      _StationPickerScreenState();
}

class _StationPickerScreenState extends ConsumerState<StationPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stationsAsync = ref.watch(stationSearchProvider(_query));
    final selectedId = ref.watch(
      settingsControllerProvider.select((s) => s.selectedStationId),
    );
    final position = ref.watch(userPositionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pilih Stasiun'),
        actions: [
          IconButton(
            tooltip: 'Segarkan',
            onPressed: () {
              ref.invalidate(stationSearchProvider(_query));
              ref.invalidate(userPositionProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari stasiun...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          if (position.valueOrNull != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(
                    Icons.my_location_rounded,
                    size: 14,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Diurutkan berdasarkan lokasi Anda',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: stationsAsync.when(
              loading: () => ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: 4,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, __) =>
                    const SkeletonBox(height: 82, borderRadius: 18),
              ),
              error: (error, _) => ErrorView(
                message: friendlyErrorMessage(error),
                onRetry: () => ref.invalidate(stationSearchProvider(_query)),
              ),
              data: (stations) {
                if (stations.isEmpty) {
                  return const EmptyView(
                    icon: Icons.location_off_rounded,
                    title: 'Stasiun tidak ditemukan',
                    message: 'Coba kata kunci lain.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    AppSpacing.bottomNavClearance,
                  ),
                  itemCount: stations.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final station = stations[index];
                    final selected = station.id == selectedId;
                    return _StationTile(
                      station: station,
                      selected: selected,
                      onSelect: () async {
                        await ref
                            .read(settingsControllerProvider.notifier)
                            .selectStation(station.id);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      onDetail: () => context.push('/station/${station.id}'),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StationTile extends StatelessWidget {
  const _StationTile({
    required this.station,
    required this.selected,
    required this.onSelect,
    required this.onDetail,
  });

  final Station station;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final online = station.isOnline;
    final statusColor = online
        ? const Color(0xFF2E7D32)
        : const Color(0xFFC62828);
    return GlassCard(
      onTap: onSelect,
      padding: const EdgeInsets.all(14),
      blur: false,
      borderColor: selected ? theme.colorScheme.primary : null,
      semanticLabel: 'Pilih stasiun ${station.name}',
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  theme.colorScheme.primaryContainer,
                  theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.sensors_rounded,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  station.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      online ? 'Online' : 'Offline',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.near_me_outlined,
                      size: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      formatDistance(station.distanceKm),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (!online && station.lastSeenAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Terakhir aktif ${relativeTime(station.lastSeenAt!)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Detail stasiun',
            onPressed: onDetail,
            icon: const Icon(Icons.info_outline_rounded),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary),
        ],
      ),
    );
  }
}
