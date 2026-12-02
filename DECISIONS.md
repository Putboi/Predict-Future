# DECISIONS

Catatan keputusan implementasi ketika `TECH_SPEC.md` memberi ruang pilihan.

## Data & state

- **Model data manual, bukan freezed/json_serializable.** Proyek dibuat tanpa
  tahap code generation agar dapat langsung dijalankan dengan `flutter pub get`.
  Semua model memakai `factory fromJson` dan `toJson` manual dengan pemetaan
  snake_case ↔ camelCase.
- **Riverpod tanpa codegen.** Menggunakan `StateNotifierProvider`,
  `FutureProvider.autoDispose.family`, dan `StateProvider` biasa.
- **Penyimpanan lokal.** `shared_preferences` dipakai untuk settings, cache
  current/forecast/history, session tamu, dan riwayat alert. `hive`/`drift` tidak
  dipakai agar dependensi lebih ringan.
- **Token auth di secure storage.** `flutter_secure_storage` menyimpan token;
  pada platform yang tidak mendukung secure storage, login tetap berjalan dengan
  penyimpanan profil di `shared_preferences`.

## Auth & admin

- Auth memakai `MockAuthRepository` (tanpa backend) sesuai izin penyederhanaan
  pada spec. Register memakai OTP demo `123456`, login menerima password ≥ 8
  karakter, dan email `admin@cuacaku.id` mendapat role admin.
- `RemoteWeatherRepository` sudah disiapkan untuk backend nyata, tetapi auth
  remote belum diimplementasikan karena backend berada di luar scope aplikasi.

## Offline, cache, & error

- `WeatherCache` menyimpan respons current/hourly/daily/history terakhir. Jika
  request gagal, provider mengembalikan cache dan menandai cuaca current sebagai
  offline. Error tanpa cache dirender sebagai state error dengan tombol retry.
- Simulasi stasiun offline dan error jaringan disediakan lewat
  `mockScenarioProvider` di halaman Pengaturan (hanya muncul saat mode mock).
- Status offline akibat cache dibedakan lewat `isOnline=false`; banner offline
  menampilkan timestamp data terakhir.

## Notifikasi & background

- Notifikasi lokal memakai `flutter_local_notifications`. Pemeriksaan ambang
  batas berjalan saat aplikasi foreground melalui polling dashboard.
- `workmanager` background fetch tidak disertakan pada versi ini untuk menjaga
  kompleksitas build; mekanisme foreground sudah memenuhi acceptance criteria
  notifikasi. Background task dapat ditambahkan tanpa mengubah `AlertController`.
- Cooldown 30 menit per jenis alert diterapkan di `AlertController` sehingga
  notifikasi tidak duplikat.

## Lokasi & stasiun

- `geolocator` dipakai untuk mengurutkan stasiun berdasarkan jarak. Jika izin
  ditolak atau platform tidak mendukung (mis. desktop), jarak dihitung dari
  koordinat default Semarang.
- Flutter 3.47 menetapkan `flutter.minSdkVersion = 24`. Spesifikasi menyebut
  Android 5.0 (API 21), tetapi framework versi ini tidak mendukung di bawah
  API 24, sehingga nilai minimum mengikuti default Flutter.
- Peta interaktif (`flutter_map`) dan pencarian alamat (`geocoding`) tidak
  disertakan; pemilihan stasiun memakai daftar + pencarian nama.

## UI

- Google Fonts tidak dipakai agar aplikasi tidak membutuhkan unduhan font saat
  runtime/offline. Tipografi memakai font sistem dengan skala Material 3.
- Ikon memakai Material Icons (siang/malam tersedia per kondisi cuaca).
- Grafik memakai `fl_chart`; overlay prediksi dihasilkan klien dari deret aktual
  sebagai ilustrasi perbandingan (sesuai Fig. 15–18 pada jurnal).
- Retrain model on-demand hanya tampil untuk role admin. Retrain mock menghasilkan
  versi model baru (`rf-YYYY-MM-DD`).
