# UI Notes — CuacaKu IoT

Catatan singkat design system yang dipakai aplikasi. Semua widget layar
sebaiknya mengambil nilai dari token di `lib/app/theme/` dan komponen di
`lib/shared/widgets/`, bukan hardcode warna/ukuran.

## Design tokens

| File | Isi |
|---|---|
| `app_colors.dart` | Palet light/dark, warna semantik, aksen sensor, glass fill/border |
| `app_typography.dart` | Skala teks (`displayLarge` 84sp → `labelSmall`) + tabular figures |
| `app_spacing.dart` | Grid 4 dp (`xs`…`xxxl`), padding layar, clearance bottom nav |
| `app_radius.dart` | Radius kartu 24, chip 999, tombol 16, sheet 28 |
| `app_shadows.dart` | Shadow lembut untuk light/dark + glow aksen |
| `app_gradients.dart` | Gradien atmosfer per kondisi cuaca, gradien tombol, area grafik |
| `app_theme.dart` | `ThemeData` Material 3 light/dark + `AppThemeTokens` |

Contoh pemakaian:

```dart
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

Container(
  padding: const EdgeInsets.all(AppSpacing.lg),
  color: AppColors.surfaceGlass(Theme.of(context).brightness),
)
```

## Komponen reusable

| Widget | Kegunaan |
|---|---|
| `GlassCard` | Permukaan kaca (`BackdropFilter`), border, shadow, efek tekan |
| `WeatherBackground` | Gradien dinamis + partikel hujan/bintang/matahari/awan |
| `AnimatedNumber` | Angka beranimasi dengan tabular figures |
| `StatusPill` | Indikator Online/Offline dengan titik berdenyut |
| `SensorMetricCard` | Kartu parameter sensor dengan aksen + animasi nilai |
| `HourlyChip`/`HourlyStrip` | Strip prakiraan per jam, item "Kini" di-highlight |
| `DailyForecastTile` | Baris prakiraan harian + bar rentang suhu bergradien |
| `InsightCard` | Ringkasan/rekomendasi otomatis (info/warning/danger) |
| `AppBottomNav` | Bottom nav floating pill dengan kapsul aktif |
| `EntranceAnimation` | Fade + slide-up berurutan untuk elemen dashboard |
| `PressableScale` | Efek scale saat ditekan + haptic feedback |
| `SkeletonBox` | Shimmer loading |
| `ErrorView` / `EmptyView` / `OfflineBanner` | State konsisten untuk error/kosong/offline |

## Menambah kondisi cuaca baru

1. Tambahkan nilai enum di `lib/shared/models/enums.dart` beserta
   `fromApi`, `apiValue`, dan `label`.
2. Tambahkan ikon di `lib/core/utils/weather_visuals.dart`
   (`weatherIcon`, `weatherIconSmall`, `conditionAccent`).
3. Tambahkan palet gradien di `lib/app/theme/app_gradients.dart`
   (`WeatherGradients.palette`) — 2–3 warna, lalu sesuaikan varian malam.
4. Jika perlu partikel khusus, tambahkan cabang di
   `_WeatherParticlesPainter` pada `weather_background.dart`.
5. Jalankan `flutter analyze` dan cek tampilan pada lebar 360 dp.

## Catatan implementasi

- Animasi dekoratif otomatis nonaktif saat `MediaQuery.disableAnimations`
  bernilai true.
- `BackdropFilter` dipakai hemat; kartu berulang di list panjang memakai
  `blur: false` agar tetap 60 fps.
- Semua teks UI berbahasa Indonesia; nama variabel/komentar berbahasa Inggris.
