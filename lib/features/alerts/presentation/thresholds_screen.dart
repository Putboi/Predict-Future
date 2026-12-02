import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/alert_thresholds.dart';
import 'alert_controller.dart';

class ThresholdsScreen extends ConsumerWidget {
  const ThresholdsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(alertControllerProvider);
    final controller = ref.read(alertControllerProvider.notifier);
    final thresholds = state.thresholds;
    final theme = Theme.of(context);

    void update(AlertThresholds next) => controller.updateThresholds(next);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ambang Batas'),
        actions: [
          IconButton(
            tooltip: 'Kembalikan default',
            onPressed: () => update(const AlertThresholds()),
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text(
            'Peringatan muncul ketika nilai sensor melewati ambang batas. Notifikasi duplikat dicegah selama 30 menit.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                _ThresholdTile(
                  icon: Icons.thermostat_rounded,
                  title: 'Suhu maksimum',
                  valueLabel: '${thresholds.tempHighC.toStringAsFixed(0)} °C',
                  slider: Slider(
                    value: thresholds.tempHighC.clamp(28, 45),
                    min: 28,
                    max: 45,
                    divisions: 17,
                    label: '${thresholds.tempHighC.toStringAsFixed(0)} °C',
                    onChanged: (value) =>
                        update(thresholds.copyWith(tempHighC: value)),
                  ),
                ),
                const Divider(height: 1),
                _ThresholdTile(
                  icon: Icons.air_rounded,
                  title: 'Kecepatan angin',
                  valueLabel: '${thresholds.windHighMs.toStringAsFixed(0)} m/s',
                  slider: Slider(
                    value: thresholds.windHighMs.clamp(3, 20),
                    min: 3,
                    max: 20,
                    divisions: 17,
                    label: '${thresholds.windHighMs.toStringAsFixed(0)} m/s',
                    onChanged: (value) =>
                        update(thresholds.copyWith(windHighMs: value)),
                  ),
                ),
                const Divider(height: 1),
                _ThresholdTile(
                  icon: Icons.speed_rounded,
                  title: 'Penurunan tekanan / 3 jam',
                  valueLabel:
                      '${thresholds.pressureDropHpa.toStringAsFixed(0)} hPa',
                  slider: Slider(
                    value: thresholds.pressureDropHpa.clamp(1, 10),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label:
                        '${thresholds.pressureDropHpa.toStringAsFixed(0)} hPa',
                    onChanged: (value) =>
                        update(thresholds.copyWith(pressureDropHpa: value)),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.umbrella_rounded),
                  title: const Text('Peringatan hujan'),
                  subtitle: const Text(
                    'Kirim notifikasi ketika sensor mendeteksi hujan',
                  ),
                  value: thresholds.rainAlertEnabled,
                  onChanged: (value) =>
                      update(thresholds.copyWith(rainAlertEnabled: value)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.tune_rounded),
              title: const Text('Ambang batas aktif'),
              subtitle: Text(
                'Suhu > ${thresholds.tempHighC.toStringAsFixed(0)} °C • '
                'Angin > ${thresholds.windHighMs.toStringAsFixed(0)} m/s • '
                'Tekanan turun > ${thresholds.pressureDropHpa.toStringAsFixed(0)} hPa',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThresholdTile extends StatelessWidget {
  const _ThresholdTile({
    required this.icon,
    required this.title,
    required this.valueLabel,
    required this.slider,
  });

  final IconData icon;
  final String title;
  final String valueLabel;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                valueLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          slider,
        ],
      ),
    );
  }
}
