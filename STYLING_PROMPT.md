# PROMPT: Styling UI Aplikasi Flutter "CuacaKu IoT"

Kamu adalah Senior Flutter UI/UX Engineer. Tugasmu: menerapkan **styling modern, interaktif, dan terasa "hidup"** pada aplikasi cuaca Flutter yang fungsinya sudah/sedang dibuat sesuai `TECH_SPEC.md`. Fokus pada tampilan, animasi, dan interaksi. **Jangan mengubah logika bisnis, model data, atau kontrak API.** Semua teks UI dalam Bahasa Indonesia, kode dan komentar dalam Bahasa Inggris.

---

## 1. Arah Desain (Design Direction)

- **Gaya:** modern, bersih, "soft glass" (glassmorphism halus) dengan gradien atmosferik yang berubah mengikuti kondisi cuaca dan waktu. Terinspirasi aplikasi cuaca premium (Apple Weather, Google Weather, Weather Atlas), tetapi bukan tiruan.
- **Kesan:** tenang, jelas, responsif. Angka suhu besar jadi pusat perhatian; elemen sekunder tidak berebut fokus.
- **Prinsip:**
  1. Satu fokus per layar (suhu saat ini).
  2. Hierarki visual kuat: ukuran, bobot, dan opasitas teks membedakan level informasi.
  3. Animasi bermakna (menjelaskan perubahan/status), bukan hiasan berlebihan.
  4. Konsisten: semua spacing, radius, dan warna berasal dari design token.
  5. Tetap terbaca di light dan dark mode.

---

## 2. Design Tokens (wajib dibuat di `lib/app/theme/`)

Buat file terpisah: `app_colors.dart`, `app_typography.dart`, `app_spacing.dart`, `app_radius.dart`, `app_shadows.dart`, `app_gradients.dart`, `app_theme.dart` (Material 3, `ThemeData` light & dark).

### 2.1 Warna
Gunakan `ColorScheme.fromSeed(seedColor: #3B82F6)` sebagai dasar, lalu override sesuai tabel.

| Token | Light | Dark |
|---|---|---|
| `background` | `#F4F7FB` | `#0B1220` |
| `surface` | `#FFFFFF` | `#121A2B` |
| `surfaceGlass` | putih 65% opasitas | putih 8% opasitas |
| `primary` | `#3B82F6` | `#60A5FA` |
| `textPrimary` | `#0F172A` | `#F1F5F9` |
| `textSecondary` | `#64748B` | `#94A3B8` |
| `success` | `#22C55E` | `#4ADE80` |
| `warning` | `#F59E0B` | `#FBBF24` |
| `danger` | `#EF4444` | `#F87171` |

Warna aksen per parameter sensor (konsisten di kartu, ikon, dan grafik):
- Suhu `#FF7A59` · Kelembapan `#38BDF8` · Angin `#2DD4BF` · Tekanan `#A78BFA` · Cahaya `#FBBF24` · Hujan `#3B82F6`

### 2.2 Gradien Latar Dinamis (per kondisi cuaca)
Implementasikan `WeatherGradients.of(condition, isNight)` dengan 2–3 warna per kondisi:

| Kondisi | Gradien (atas → bawah) |
|---|---|
| `sunny` | `#4FACFE → #00C6FB` hangat ke `#FFD27D` |
| `partly_cloudy` | `#6DA9E4 → #A9C9EE` |
| `cloudy` | `#8E9EAB → #CBD5E1` |
| `rain` | `#3A506B → #5C7A99` |
| `heavy_rain` / `thunderstorm` | `#1F2A44 → #3B4A6B` |
| `night_clear` | `#0B1026 → #1B2A5A` |
| `night_cloudy` | `#1A2238 → #3A4663` |

Transisi antar gradien: `AnimatedContainer` / `TweenAnimationBuilder<Color?>` durasi **800 ms**, kurva `Curves.easeInOutCubic`. Mode gelap menurunkan kecerahan gradien (overlay hitam ±20%).

### 2.3 Tipografi
- Font: **Inter** atau **Poppins** via `google_fonts` (pilih salah satu, konsisten). Fallback aman bila offline.
- Skala:
  - `displayHuge` 84 sp, weight 200–300 (suhu utama)
  - `headline` 24 sp, w600
  - `title` 18 sp, w600
  - `body` 15 sp, w400
  - `caption` 12 sp, w500, `textSecondary`
- Angka berubah (suhu, kecepatan angin) pakai `FontFeature.tabularFigures()` agar tidak bergeser saat nilai berganti.

### 2.4 Spacing, Radius, Shadow
- Spacing (grid 4 dp): `4, 8, 12, 16, 20, 24, 32`. Padding layar horizontal **20 dp**.
- Radius: kartu `24`, chip `999`, tombol `16`, bottom sheet `28` (atas).
- Shadow lembut: blur 24, offset (0, 8), warna hitam 8% (light) / hitam 30% (dark). Jangan pakai shadow tebal.

---

## 3. Komponen Reusable (`lib/shared/widgets/`)

Buat dan gunakan ulang komponen berikut:

1. **`GlassCard`** — container dengan `BackdropFilter(ImageFilter.blur(sigmaX: 18, sigmaY: 18))`, warna `surfaceGlass`, border 1 dp putih 20%, radius 24. Parameter: `onTap`, `padding`. Tambahkan efek tekan (lihat 4.3).
2. **`WeatherBackground`** — latar gradien dinamis + lapisan partikel opsional (lihat 5).
3. **`SensorTile`** — kartu 1 parameter: ikon berwarna aksen di lingkaran lembut, label, nilai besar, satuan, *mini sparkline* 12 titik terakhir.
4. **`AnimatedNumber`** — angka yang menghitung naik/turun ke nilai baru (`TweenAnimationBuilder<double>`, 600 ms, `easeOutCubic`).
5. **`HourlyChip`** — jam, ikon, suhu, peluang hujan; item "sekarang" diberi highlight.
6. **`DailyForecastRow`** — hari, ikon, peluang hujan, bar rentang suhu min–maks bergradien (`LinearGradient` biru → oranye), posisi bar proporsional terhadap rentang mingguan.
7. **`StatusPill`** — indikator Online (hijau berdenyut) / Offline (abu) dengan teks "Diperbarui 2 menit lalu".
8. **`SkeletonBox`** — shimmer loading (`shimmer` package atau `flutter_animate.shimmer`).
9. **`EmptyState` / `ErrorState`** — ilustrasi sederhana (Lottie/ikon besar), pesan ramah, tombol "Coba lagi".
10. **`InsightCard`** — kartu ringkasan teks otomatis dengan ikon dan aksen warna sesuai tingkat (info/warning/danger).
11. **`AppBottomNav`** — bottom nav "floating pill": melayang 12 dp dari tepi, radius 28, glass, indikator tab aktif berupa kapsul yang bergeser halus (`AnimatedAlign`/`AnimatedContainer`), ikon berganti outline → filled.

---

## 4. Interaksi & Animasi

Gunakan package: `flutter_animate`, `lottie`, `animations`, `shimmer`, `google_fonts`. Hormati pengaturan sistem *reduce motion* (`MediaQuery.disableAnimations`) → matikan animasi dekoratif.

### 4.1 Animasi Masuk (Entrance)
- Saat Dashboard muncul: elemen muncul berurutan (**staggered**): fade + slide-up 16 dp, delay 60 ms per elemen, durasi 450 ms, `Curves.easeOutCubic`.
- Grid `SensorTile` masuk dengan scale 0.94 → 1 + fade, stagger 50 ms.

### 4.2 Transisi Layar
- Pindah tab: `FadeThroughTransition` (paket `animations`).
- Ke halaman detail: `SharedAxisTransition` (sumbu horizontal) atau `Hero` pada ikon cuaca/kartu.
- Bottom sheet detail hari: drag handle, `DraggableScrollableSheet`, sudut atas membulat.

### 4.3 Micro-interactions
- **Tekan kartu:** scale ke 0.97 saat ditekan (120 ms) lalu kembali; sertakan `HapticFeedback.selectionClick()`.
- **Pull-to-refresh:** indikator custom (ikon awan/matahari berputar) dengan `HapticFeedback.mediumImpact()` saat refresh dimulai.
- **Update data real-time:** saat nilai sensor berubah, angka menghitung ke nilai baru (`AnimatedNumber`) dan kartu berkedip halus (flash aksen 300 ms).
- **Toggle / chip / segmented control:** transisi warna dan ukuran 200 ms.
- **Tombol:** ripple halus + loading state (spinner kecil menggantikan teks, lebar tetap).
- **Ganti tema:** transisi cross-fade 300 ms, bukan lompat.

### 4.4 Animasi Cuaca
- **Ikon cuaca utama:** animasi Lottie loop untuk tiap kondisi (matahari berputar pelan, awan bergeser, hujan jatuh, petir berkedip). Siapkan fallback ikon statis bila file Lottie tidak ada.
- **Indikator angin:** ikon kincir/baling-baling yang kecepatan putarnya proporsional dengan nilai m/s.
- **Tekanan udara:** gauge setengah lingkaran (`CustomPainter`) dengan jarum beranimasi.
- **Kelembapan:** ikon tetesan yang terisi sesuai persentase (animasi fill).
- **Status hujan:** ikon tetes bergetar halus saat `rain_detected = true`.

---

## 5. Efek Latar Atmosferik (Opsional tapi Diutamakan)

Pada `WeatherBackground`, tambahkan lapisan ringan via `CustomPainter` + `AnimationController`:
- **Hujan:** 40–80 garis tipis miring jatuh, kecepatan berbeda tiap partikel.
- **Cerah siang:** kilau matahari (radial gradient berdenyut pelan).
- **Malam cerah:** bintang berkelip acak.
- **Berawan:** 2–3 bentuk awan blur yang bergeser lambat.
Batasi jumlah partikel, bungkus dengan `RepaintBoundary`, dan matikan saat app di background atau *reduce motion* aktif.

---

## 6. Spesifikasi Per Layar

### 6.1 Dashboard (Beranda)
- Latar penuh `WeatherBackground`; `SafeArea` + `CustomScrollView` dengan `SliverAppBar` yang **menyusut** saat scroll (nama lokasi + suhu kecil tampil di bar saat header utama menghilang).
- **Header:** nama stasiun (tap membuka pemilih stasiun), `StatusPill`, tombol refresh.
- **Hero cuaca:** ikon Lottie besar, `AnimatedNumber` suhu 84 sp, kondisi, "Terasa seperti …", min/maks hari ini. Teks putih dengan sedikit shadow agar terbaca di gradien terang.
- **Strip per jam:** `GlassCard` berisi list horizontal `HourlyChip`, snap scrolling.
- **Grid 2 kolom `SensorTile`** (6 kartu), tinggi seragam, tap → ke Grafik parameter itu.
- **`InsightCard`** berisi rekomendasi singkat.
- **Prakiraan 3 hari** dalam `GlassCard` dengan `DailyForecastRow`.
- Skeleton shimmer selama loading awal, bukan spinner layar penuh.

### 6.2 Prakiraan
- Segmented control "Per Jam | 7 Hari" dengan indikator geser animasi.
- Daftar 7 hari memakai `DailyForecastRow`; tap membuka bottom sheet detail dengan animasi.
- Grafik per jam: area chart suhu (gradien isi) + bar peluang hujan di bawahnya.

### 6.3 Grafik Sensor
- Chips parameter horizontal (berwarna aksen saat terpilih), segmented control rentang waktu.
- `fl_chart` LineChart: garis halus (`isCurved: true`, curveSmoothness 0.3), area bawah gradien aksen → transparan, tanpa grid vertikal, grid horizontal sangat tipis, titik hanya muncul saat disentuh, tooltip glass dengan nilai + waktu, animasi gambar garis 700 ms saat data berganti.
- Kartu statistik Min / Rata-rata / Maks di atas grafik dengan `AnimatedNumber`.
- Mode "Aktual vs Prediksi": garis aktual solid, prediksi putus-putus (dash) warna berbeda, legend interaktif (tap untuk sembunyikan seri).

### 6.4 Pilih Stasiun
- Search bar glass dengan animasi fokus (border + shadow).
- Daftar stasiun: kartu dengan jarak, status online, tombol favorit (ikon hati beranimasi *pop*).

### 6.5 Peringatan
- Kartu peringatan berwarna sesuai tingkat (garis kiri tebal 4 dp berwarna severity), ikon, waktu relatif.
- Geser untuk hapus (`Dismissible`) dengan latar merah + ikon tempat sampah; tersedia aksi "Urungkan" lewat SnackBar.
- Pengaturan ambang batas memakai `Slider` bernilai tampil di atas jempol slider.

### 6.6 Auth (Login / Register / OTP / Reset)
- Latar gradien lembut, logo di atas, form dalam `GlassCard`.
- Input: label melayang, radius 16, ikon prefix, validasi inline dengan transisi pesan error (fade + slide 4 dp), tombol tampil/sembunyi password.
- OTP: 6 kotak input terpisah dengan auto-fokus berikutnya, animasi *shake* saat salah, hitung mundur kirim ulang.
- Tombol utama lebar penuh, tinggi 52 dp, gradien primer, loading state.

### 6.7 Pengaturan
- Grup berbentuk kartu (section header kecil huruf kapital `caption`).
- Toggle tema dengan pratinjau (terang / gelap / sistem) berbentuk 3 kartu pilih.
- Perubahan satuan langsung berpengaruh di seluruh app (nilai di layar berubah dengan animasi angka).

### 6.8 Splash & Onboarding
- Splash: logo skala 0.8 → 1 + fade, latar gradien, ±1 detik.
- Onboarding 3 halaman (opsional): `PageView` dengan indikator titik yang memanjang pada halaman aktif, ilustrasi Lottie.

---

## 7. Dark Mode

- Jangan sekadar membalik warna. Gunakan token dark di atas; kartu kaca lebih transparan dengan border tipis; gradien cuaca digelapkan.
- Pastikan teks di atas gradien tetap kontras ≥ 4.5:1 (tambahkan overlay gelap tipis bila perlu).
- Grafik: garis lebih terang, grid lebih redup.

---

## 8. Aksesibilitas & Responsif

- Target sentuh ≥ 48×48 dp.
- Dukung skala teks sistem hingga 1.3× tanpa overflow (gunakan `Flexible`, `FittedBox` pada angka besar).
- Berikan `Semantics` label pada ikon cuaca dan kartu sensor (contoh: "Suhu 31 derajat Celsius").
- Jangan mengandalkan warna saja untuk status; sertakan ikon/teks.
- Layout 360–430 dp lebar tanpa overflow; pada tablet batasi lebar konten maksimum 600 dp dan rata tengah.

---

## 9. Performa

- Gunakan `const` sebisa mungkin; pecah widget besar.
- `RepaintBoundary` pada latar partikel, chart, dan gauge.
- Batasi `BackdropFilter` (mahal): maksimal ±6 sekaligus di layar; hindari di dalam list panjang yang scroll cepat, ganti dengan warna semi-transparan bila terasa patah.
- Cache file Lottie, hindari file > 150 KB per animasi.
- Target 60 fps di perangkat menengah; uji dengan `flutter run --profile` dan DevTools.

---

## 10. Aset yang Dibutuhkan

Struktur `assets/`:
```
assets/
├─ lottie/   sunny.json, partly_cloudy.json, cloudy.json, rain.json, thunder.json, night_clear.json, night_cloudy.json, loading.json
├─ icons/    (SVG ikon sensor jika tidak memakai Material Symbols)
└─ images/   logo.png
```
Gunakan animasi Lottie bebas lisensi (LottieFiles, cek lisensi) atau buat ikon sendiri. Jika aset belum tersedia, buat `placeholder` ikon Material dan beri TODO, jangan blokir pekerjaan.

---

## 11. Aturan Kerja

1. Mulai dengan membuat design tokens + `app_theme.dart`, lalu komponen reusable, baru terapkan ke layar satu per satu: Dashboard → Prakiraan → Grafik → Stasiun → Peringatan → Auth → Pengaturan.
2. Jangan hardcode warna/ukuran di widget layar; selalu pakai token.
3. Jangan mengubah state management, repository, atau model data.
4. Setiap layar harus punya state: loading (skeleton), error, kosong, offline, dan stasiun offline, semuanya dengan styling yang sama konsisten.
5. Setelah selesai tiap layar, jalankan `flutter analyze` dan pastikan tidak ada overflow pada lebar 360 dp.
6. Buat `UI_NOTES.md` berisi daftar token, komponen, dan cara menambah kondisi cuaca baru.

## 12. Kriteria Selesai

- Seluruh layar memakai token dan komponen yang sama, tampil konsisten di light dan dark.
- Latar dashboard berubah halus sesuai kondisi cuaca dan siang/malam.
- Angka sensor beranimasi saat data berubah; kartu dan tombol memberi umpan balik sentuh.
- Transisi antar layar halus tanpa patah di perangkat menengah.
- Tidak ada overflow, tidak ada warning dari `flutter analyze`.
- Animasi dekoratif otomatis mati saat *reduce motion* aktif.
