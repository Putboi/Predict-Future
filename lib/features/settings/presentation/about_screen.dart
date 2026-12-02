import 'package:flutter/material.dart';

import '../../../app/constants.dart';
import '../../../core/config/env.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _hardware = [
    ('ESP32', 'Mikrokontroler dengan Wi-Fi'),
    ('DHT21 / DHT22', 'Sensor suhu dan kelembapan'),
    ('BMP180 / BMP280', 'Sensor tekanan udara (I2C)'),
    ('Anemometer', 'Sensor kecepatan angin'),
    ('LDR + 10 kΩ', 'Sensor intensitas cahaya'),
    ('FC-37 / YL-83', 'Sensor deteksi hujan'),
  ];

  static const _features = [
    'Dashboard cuaca real-time dari stasiun IoT',
    'Prakiraan 7 hari dan 48 jam berbasis Random Forest',
    'Grafik riwayat multi-parameter 1 jam - 30 hari',
    'Peringatan lokal dengan ambang batas yang dapat diatur',
    'Mode offline dengan data cache terakhir',
    'Dukungan mode mock tanpa backend',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Aplikasi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primary,
                    theme.colorScheme.primary.withValues(alpha: 0.6),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.cloud_sync_rounded,
                size: 48,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              AppConstants.appName,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Center(
            child: Text(
              'Versi ${AppConstants.appVersion}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Aplikasi stasiun cuaca IoT untuk memantau kondisi cuaca real-time '
                'dari sensor ESP32 serta menampilkan prakiraan berbasis Machine Learning. '
                'Dibangun sebagai tugas besar mata kuliah Internet of Things.',
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle(title: 'Perangkat Keras', icon: Icons.memory_rounded),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < _hardware.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.sensors_rounded),
                    title: Text(_hardware[i].$1),
                    subtitle: Text(_hardware[i].$2),
                    dense: true,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle(title: 'Fitur Utama', icon: Icons.auto_awesome_rounded),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (final feature in _features)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              feature,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle(
            title: 'Model Machine Learning',
            icon: Icons.insights_rounded,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Random Forest Regressor (100 estimator)',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Target: suhu, kelembapan, kecepatan angin, dan tekanan udara. '
                    'Model di-retrain berkala dengan data historis dan data sensor lokal. '
                    'Metrik evaluasi: MAE, RMSE, dan R².',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: Icon(
                Env.useMock
                    ? Icons.science_outlined
                    : Icons.cloud_done_outlined,
              ),
              title: Text(
                Env.useMock ? 'Mode Mock aktif' : 'Terhubung ke backend',
              ),
              subtitle: Text(
                Env.useMock
                    ? 'Data dihasilkan lokal tanpa backend'
                    : 'Base URL: ${Env.baseUrl}',
              ),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              '© 2026 CuacaKu IoT • Tugas Besar IoT',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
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
    );
  }
}
