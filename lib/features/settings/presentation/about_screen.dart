import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/constants.dart';
import '../../../app/providers.dart';
import '../../../core/config/env.dart';
import 'settings_controller.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  static const _hardware = [
    ('ESP32-WROOM-32E Sender', 'Node pembaca 5 sensor cuaca via ESP-NOW (Power Bank 22,5W)'),
    ('ESP32-WROOM-32E Receiver', 'Penerima ESP-NOW & pengirim ke Firebase RTDB (USB 5V)'),
    ('DHT22', 'Sensor suhu (°C) dan kelembapan udara (%)'),
    ('BMP180 (I2C)', 'Sensor tekanan barometrik (hPa)'),
    ('Anemometer 3-Cup (Interrupt)', 'Sensor kecepatan angin (m/s)'),
    ('LDR Sensor Module', 'Sensor intensitas cahaya (lux, ADC1)'),
    ('Rain Sensor FC-37 / YL-83', 'Sensor deteksi & intensitas hujan (%)'),
  ];

  static const _features = [
    'Monitoring live ESP32 tiap 5 detik via Firebase Realtime Database',
    'Notifikasi latar belakang 24 jam (tetap muncul walau aplikasi ditutup)',
    'Micro-Storm Fusion Radar: deteksi dini badai lokal dari fusi 5 sensor ESP32',
    'Prediksi 7 hari & 48 jam on-device dengan Hybrid Linear-Boosted GBDT (2 dataset gratis tanpa API)',
    'Rujukan AccuWeather (opsional) dengan Auto-Fallback ke BMKG RI Kel. Tembalang & Open-Meteo',
    'Explainable AI (XAI) & Lab Simulasi "What-If" interaktif real-time',
    'Grafik riwayat multi-parameter + ekspor CSV & In-App Auto-Updater via GitHub Releases',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final useMock = ref.watch(
      settingsControllerProvider.select((s) => s.useMockData),
    );
    final modelInfoAsync = ref.watch(mlModelInfoProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Aplikasi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.28),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Image.asset(
                  'assets/images/app_logo.png',
                  fit: BoxFit.cover,
                ),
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
                'dari dua mikrokontroler ESP32 (ESP-NOW → Firebase Realtime Database) '
                'serta memprediksi cuaca hingga 7 hari ke depan secara on-device '
                'menggunakan Machine Learning.',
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
              child: modelInfoAsync.when(
                data: (info) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.algorithm,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Versi Model: ${info.modelVersion}\n'
                      'Cakupan Lokasi: ${info.datasetLocation}\n'
                      'Periode Data Latih: ${info.datasetRange} (${info.hourlyRows} baris/jam • ${info.dailyRows} hari)\n'
                      'Tekanan Referensi Elevasi: ${info.referencePressureHpa.toStringAsFixed(1)} hPa\n\n'
                      'Evaluasi ${info.evaluationLabel} (rata-rata 7 hari):\n'
                      '• MAE Suhu: ${info.avgTempMae.toStringAsFixed(2)} °C\n'
                      '• MAE Kelembapan: ${info.avgHumidityMae.toStringAsFixed(1)}%\n'
                      '• MAE Tekanan: ${info.avgPressureMae.toStringAsFixed(2)} hPa\n'
                      '• MAE Angin: ${info.avgWindMae.toStringAsFixed(2)} m/s\n'
                      '• R² Prediksi H+1: ${info.h1AvgR2Pct.toStringAsFixed(1)}%\n'
                      '• Akurasi Hujan: ${(info.avgRainAccuracy * 100).toStringAsFixed(1)}% (F1 ${info.avgRainF1.toStringAsFixed(3)} • ROC-AUC ${info.avgRainRocAuc.toStringAsFixed(3)})',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text(
                  'Hybrid Linear-Boosted GBDT On-Device',
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle(
            title: 'Dataset Pendukung yang Digunakan',
            icon: Icons.storage_rounded,
          ),
          Card(
            child: modelInfoAsync.when(
              data: (info) {
                if (info.sources.isEmpty) {
                  return ListTile(
                    leading: const Icon(Icons.dataset_outlined),
                    title: Text(info.datasetSource),
                    subtitle: Text('${info.datasetLocation} • ${info.datasetRange}'),
                  );
                }
                return Column(
                  children: [
                    for (var i = 0; i < info.sources.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                i == 0
                                    ? Icons.verified_rounded
                                    : i == 1
                                    ? Icons.cloud_queue_rounded
                                    : i == 2
                                    ? Icons.satellite_alt_rounded
                                    : i == 3
                                    ? Icons.public_rounded
                                    : Icons.sensors_rounded,
                                size: 18,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    info.sources[i].name,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${info.sources[i].location} • ${info.sources[i].range} (${info.sources[i].records})',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    info.sources[i].role,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: LinearProgressIndicator(),
              ),
              error: (_, _) => const ListTile(
                leading: Icon(Icons.dataset_outlined),
                title: Text('Opsi A: BMKG WMO 96839 + Open-Meteo ERA5 Tembalang 214 m'),
                subtitle: Text('100% Gratis tanpa API key • Auto-Fallback Rujukan AccuWeather → BMKG RI'),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: Icon(
                useMock
                    ? Icons.science_outlined
                    : Icons.cloud_done_outlined,
              ),
              title: Text(
                useMock ? 'Mode Mock aktif' : 'Terhubung ke Firebase RTDB',
              ),
              subtitle: Text(
                useMock
                    ? 'Data dihasilkan lokal untuk demo'
                    : Env.firebaseDbUrl,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              '© 2026 ${AppConstants.appName} • Tugas Besar IoT',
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
