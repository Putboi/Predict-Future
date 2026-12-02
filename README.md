# CuacaKu IoT

Aplikasi Flutter untuk stasiun cuaca IoT berbasis ESP32. Aplikasi menampilkan data
sensor real-time, prakiraan per jam dan harian dari model Machine Learning, grafik
riwayat, peringatan lokal, serta pengaturan satuan dan tema.

## Fitur

- Dashboard: 6 parameter sensor, kondisi cuaca, strip 24 jam, insight otomatis,
  ringkasan 3 hari, pull-to-refresh, auto-refresh, dan cache offline.
- Prakiraan: 7 hari, 48 jam, pemilihan tanggal, detail harian, dan retrain model
  untuk admin.
- Grafik: suhu, kelembapan, angin, tekanan, cahaya, hujan untuk rentang
  1 jam / 24 jam / 7 hari / 30 hari, overlay aktual vs prediksi, dan tabel data.
- Autentikasi: register + OTP, login, lupa password, mode tamu, profil.
- Peringatan: notifikasi lokal, ambang batas yang dapat diatur, riwayat, dan
  pencegahan duplikat 30 menit.
- Pengaturan: satuan suhu/angin/tekanan, tema, interval refresh, stasiun aktif.
- Mock mode lengkap tanpa backend + simulasi stasiun offline dan error jaringan.

## Menjalankan

```bash
flutter pub get
flutter run --dart-define=USE_MOCK=true
```

Mode mock aktif secara default (`USE_MOCK=true`). Untuk memakai backend nyata:

```bash
flutter run \
  --dart-define=USE_MOCK=false \
  --dart-define=BASE_URL=https://host-anda/api/v1
```

`BASE_URL` harus mengarah ke root API (contoh: `https://host/api/v1`).

### Akun demo

- Login menerima email apa pun dengan password minimal 8 karakter.
- Email `admin@cuacaku.id` memberi role admin (tombol retrain model).
- OTP demo ditampilkan langsung pada dialog: `123456`.
- Tombol **Lanjut tanpa login** tersedia untuk mode tamu.

### Simulasi kondisi UI

Buka **Pengaturan → Pengembangan (Mock)** lalu pilih:

- `Normal` — stasiun mengirim data.
- `Stasiun offline` — dashboard menampilkan banner offline + data terakhir.
- `Error jaringan` — dashboard menampilkan state error + tombol retry.

## Struktur Proyek

```
lib/
├─ main.dart
├─ app/            # app, router go_router, theme, providers/DI, shell
├─ core/           # config, error handling, formatters, utilitas cuaca/geo
├─ features/
│  ├─ auth/        # splash, onboarding, login, register, OTP, profil
│  ├─ dashboard/   # beranda + insight
│  ├─ forecast/    # prakiraan 7 hari, 48 jam, detail harian
│  ├─ charts/      # grafik sensor multi-parameter
│  ├─ station/     # pencarian & detail stasiun, GPS
│  ├─ alerts/      # engine, notifikasi lokal, riwayat, ambang batas
│  └─ settings/    # satuan, tema, tentang, controller
└─ shared/         # model data, repository (mock/remote), cache, widget
```

Arsitektur yang dipakai adalah feature-first dengan pemisahan presentation,
domain, dan data. UI tidak mengakses Dio secara langsung; semua lewat
`WeatherRepository`.

## Testing & Kualitas

```bash
flutter analyze
flutter test
flutter build apk --release
```

Test mencakup konversi satuan, aturan fallback kondisi cuaca, aturan alert, dan
widget test layar Dashboard dalam mock mode.

## Catatan Backend

Kontrak API mengikuti `TECH_SPEC.md` (bagian 4–5). `RemoteWeatherRepository`
memetakan endpoint auth/JWT, stasiun, current, history, forecast, alerts, dan
retrain model. Pada mode non-mock, token JWT dibaca dari secure storage dan
disisipkan otomatis oleh interceptor Dio.
