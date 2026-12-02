# TECH SPEC — Aplikasi Flutter Weather Station IoT (ESP32)

> Dokumen ini ditujukan untuk coding agent. Tujuan: membangun aplikasi mobile Flutter yang menampilkan cuaca real-time dari sensor IoT (ESP32), ramalan cuaca beberapa hari ke depan berbasis Machine Learning, serta fitur umum aplikasi cuaca.
> Referensi: Sayor et al., "IoT-driven real-time weather measurement and forecasting mobile application with machine learning integration", Array 27 (2025) 100474.

---

## 1. Ringkasan Proyek

| Item | Keterangan |
|---|---|
| Nama aplikasi (working title) | **CuacaKu IoT** (boleh diganti) |
| Platform | Android (min SDK 21), iOS opsional |
| Framework | Flutter 3.22+ / Dart 3.x |
| Konteks | Tugas akhir mata kuliah IoT |
| Sumber data real-time | Sensor lokal via ESP32 → Backend REST API → Aplikasi |
| Prediksi | Model ML (Random Forest) di backend, di-retrain berkala (incremental retraining) |
| Lokasi awal | Semarang, Jawa Tengah (koordinat default: -6.9932, 110.4203) |

### 1.1 Parameter yang diukur
Temperatur, kelembapan, tekanan udara, kecepatan angin, intensitas cahaya, status hujan.

### 1.2 Scope
- **In scope:** aplikasi Flutter, kontrak API, model data, mock data mode, spesifikasi payload dari ESP32, rancangan backend minimal.
- **Out of scope untuk coding agent Flutter:** firmware ESP32 dan training ML (hanya didefinisikan kontraknya di bagian 4, 5, dan 9).

---

## 2. Arsitektur Sistem

```
[Sensor: DHT21/DHT22, BMP180/BMP280, Anemometer, LDR, Rain sensor]
                │
           [ESP32]  ── Wi-Fi (HTTP POST JSON tiap 10–60 detik) ──►  [FastAPI Backend + MySQL]
                                                                        │
                                                          [ML Service: Random Forest + retraining]
                                                                        │
                                                       REST API (HTTPS) │
                                                                        ▼
                                                          [Flutter Mobile App]
                                                    (polling/refresh + local notification)
```

Catatan desain:
- Pada jurnal, transmitter memakai Arduino Uno + LoRa dan receiver ESP32. Pada proyek ini **ESP32 dipakai langsung sebagai sensor node** yang terhubung Wi-Fi (lebih sederhana). LoRa bersifat **opsional/future work**.
- Aplikasi **tidak** berkomunikasi langsung dengan ESP32. Semua lewat backend agar data tersimpan dan bisa dipakai model ML.
- Jika data sensor tidak tersedia (stasiun offline), aplikasi fallback ke tampilan "stasiun offline" dengan data terakhir + timestamp.

---

## 3. Tech Stack Aplikasi Flutter

| Kebutuhan | Package yang direkomendasikan |
|---|---|
| State management | `flutter_riverpod` (+ `riverpod_annotation` opsional) |
| Navigasi | `go_router` |
| HTTP client | `dio` |
| Model / JSON | `freezed` + `json_serializable` |
| Chart | `fl_chart` |
| Lokasi / GPS | `geolocator`, `geocoding` |
| Notifikasi lokal | `flutter_local_notifications` |
| Background fetch | `workmanager` (cek ambang batas periodik) |
| Penyimpanan lokal | `shared_preferences` (setting), `hive` atau `drift` (cache data) |
| Secure storage | `flutter_secure_storage` (token auth) |
| Format tanggal | `intl` |
| Ikon cuaca | `weather_icons` atau set ikon custom (SVG via `flutter_svg`) |
| Animasi (opsional) | `lottie` |
| Connectivity | `connectivity_plus` |
| Testing | `flutter_test`, `mocktail` |

Arsitektur: **feature-first + clean architecture ringan** (presentation / domain / data).

```
lib/
├─ main.dart
├─ app/                 # router, theme, DI, constants
├─ core/                # network (dio), error handling, utils, extensions
├─ features/
│  ├─ auth/             # login, register, OTP, forgot password
│  ├─ dashboard/        # cuaca hari ini
│  ├─ forecast/         # hourly + daily forecast
│  ├─ station/          # pilih/cari stasiun
│  ├─ charts/           # grafik riwayat sensor
│  ├─ alerts/           # notifikasi & ambang batas
│  ├─ settings/         # unit, tema, notifikasi, profil
│  └─ about/            # info stasiun, perangkat keras
└─ shared/              # widget reusable, model bersama
```

---

## 4. Kontrak Data dari ESP32 → Backend

ESP32 mengirim `POST /api/v1/sensor-readings` dengan header `X-Device-Key: <API_KEY_DEVICE>`.

```json
{
  "station_id": "STN-001",
  "timestamp": "2026-12-02T10:30:00+07:00",
  "temperature_c": 31.4,
  "humidity_pct": 68.2,
  "pressure_hpa": 1008.7,
  "wind_speed_ms": 2.6,
  "light_lux": 54000,
  "rain_detected": false,
  "rain_intensity_pct": 0
}
```

Pembacaan sensor (acuan jurnal, boleh disesuaikan):

| Parameter | Sensor | Catatan |
|---|---|---|
| Suhu & kelembapan | DHT21 / DHT22 | Interval baca min. 2 detik |
| Tekanan udara | BMP180 / BMP280 (I2C) | Tegangan 3.3V |
| Kecepatan angin | Anemometer (output pulsa/analog) | Konversi pulsa → m/s di firmware |
| Intensitas cahaya | LDR + resistor 10 kΩ (ADC) | Nilai relatif, bukan lux akurat; boleh pakai persen |
| Hujan | FC-37 / YL-83 rain sensor | Digital (ya/tidak) + analog (intensitas) |

> Perhatian ESP32: ADC2 tidak bisa dipakai saat Wi-Fi aktif → gunakan pin ADC1 (GPIO32–39) untuk LDR/rain analog. Anemometer pulsa pakai interrupt.

---

## 5. Kontrak REST API (Backend FastAPI)

Base URL: `https://<host>/api/v1` — semua respons JSON, waktu ISO 8601 (zona WIB, UTC+7). Autentikasi user: `Authorization: Bearer <JWT>`.

### 5.1 Auth

| Method | Endpoint | Fungsi |
|---|---|---|
| POST | `/auth/register` | Daftar (name, email, password) |
| POST | `/auth/otp/request` | Kirim OTP ke email (registrasi / reset password) |
| POST | `/auth/otp/verify` | Verifikasi OTP |
| POST | `/auth/login` | Login → `access_token`, `refresh_token` |
| POST | `/auth/password/reset` | Reset password (email + OTP + password baru) |
| GET | `/users/me` | Profil user login |

### 5.2 Stasiun & Cuaca

| Method | Endpoint | Fungsi |
|---|---|---|
| GET | `/stations?query=&lat=&lng=` | Daftar / cari stasiun (urut jarak jika lat/lng diberikan) |
| GET | `/stations/{id}` | Detail stasiun + status online/offline |
| GET | `/stations/{id}/current` | Pembacaan sensor terbaru |
| GET | `/stations/{id}/history?param=&range=` | Riwayat (`range`: `1h`, `24h`, `7d`, `30d`) |
| GET | `/stations/{id}/forecast/hourly?hours=24` | Prediksi per jam |
| GET | `/stations/{id}/forecast/daily?days=7` | Prediksi harian |
| GET | `/stations/{id}/alerts` | Peringatan aktif |
| POST | `/model/retrain` | (Admin) memicu retraining model |

### 5.3 Contoh Respons

**GET `/stations/STN-001/current`**
```json
{
  "station_id": "STN-001",
  "station_name": "Stasiun Kampus",
  "is_online": true,
  "updated_at": "2026-12-02T10:30:00+07:00",
  "temperature_c": 31.4,
  "feels_like_c": 36.1,
  "humidity_pct": 68.2,
  "pressure_hpa": 1008.7,
  "wind_speed_ms": 2.6,
  "wind_direction_deg": null,
  "light_lux": 54000,
  "rain_detected": false,
  "rain_intensity_pct": 0,
  "condition": "cloudy",
  "condition_label": "Berawan",
  "today_min_c": 25.0,
  "today_max_c": 33.5
}
```

**GET `/stations/STN-001/forecast/daily?days=7`**
```json
{
  "station_id": "STN-001",
  "generated_at": "2026-12-02T06:00:00+07:00",
  "model_version": "rf-2026-12-01",
  "days": [
    {
      "date": "2026-12-03",
      "temp_min_c": 25.1,
      "temp_max_c": 33.0,
      "temp_avg_c": 28.9,
      "humidity_pct": 74,
      "pressure_hpa": 1009.2,
      "wind_speed_ms": 2.9,
      "rain_probability_pct": 60,
      "condition": "rain",
      "condition_label": "Hujan"
    }
  ]
}
```

**Format error standar**
```json
{ "error": { "code": "STATION_OFFLINE", "message": "Stasiun tidak mengirim data > 5 menit" } }
```

### 5.4 Enum `condition`
`sunny`, `partly_cloudy`, `cloudy`, `rain`, `heavy_rain`, `thunderstorm`, `night_clear`, `night_cloudy`.

Aturan fallback di sisi klien jika `condition` tidak ada: `rain_detected` → `rain`; suhu > 30 dan intensitas cahaya tinggi → `sunny`; selainnya `cloudy`. (Mengacu aturan sederhana pada jurnal.)

### 5.5 Sumber data pelengkap (opsional)
Jika model lokal belum cukup data, backend boleh melengkapi dengan Open-Meteo / Visual Crossing sebagai fallback forecast. Aplikasi tidak perlu tahu; cukup membaca field `source` (`"local_model"` / `"external"`) bila ingin menampilkan label.

---

## 6. Model Data (Dart)

Gunakan `freezed` + `json_serializable`, snake_case ↔ camelCase.

- `User { id, name, email }`
- `Station { id, name, lat, lng, isOnline, lastSeenAt, distanceKm? }`
- `CurrentWeather { stationId, updatedAt, temperatureC, feelsLikeC, humidityPct, pressureHpa, windSpeedMs, lightLux, rainDetected, rainIntensityPct, condition, conditionLabel, todayMinC, todayMaxC }`
- `HourlyForecast { time, temperatureC, rainProbabilityPct, windSpeedMs, condition }`
- `DailyForecast { date, tempMinC, tempMaxC, tempAvgC, humidityPct, pressureHpa, windSpeedMs, rainProbabilityPct, condition }`
- `SensorPoint { time, value }` (untuk chart)
- `WeatherAlert { id, type, severity, title, message, createdAt, isRead }`
- `AlertThresholds { tempHighC, windHighMs, rainAlertEnabled, pressureDropHpa }`
- `AppSettings { tempUnit (C/F), windUnit (m/s, km/h, knots), pressureUnit (hPa, mmHg), themeMode, notificationsEnabled, selectedStationId, refreshIntervalSec }`

---

## 7. Fitur & Layar (Functional Requirements)

### 7.1 Alur Aplikasi
Splash (±1 detik, minta izin lokasi) → cek token → jika belum login: Onboarding/Login/Register; jika sudah: Home (bottom navigation).

### 7.2 Autentikasi (FR-AUTH)
- Register: name, email, password (validasi form: email valid, password ≥ 8 karakter), lalu verifikasi OTP 6 digit via dialog.
- Login: email + password. Simpan token di secure storage; auto-refresh token.
- Lupa password: email → OTP → password baru.
- Logout dari drawer/settings.
- **Opsi mode tamu:** tombol "Lanjut tanpa login" (hanya lihat data, fitur akun nonaktif) — untuk memudahkan demo.

### 7.3 Bottom Navigation (4 tab)
1. **Beranda** (Dashboard)
2. **Prakiraan** (Forecast)
3. **Grafik** (Sensor History)
4. **Pengaturan** (Settings, termasuk Peringatan)

### 7.4 Dashboard / Beranda (FR-DASH) — fitur utama
Komponen dari atas ke bawah:
1. **Header:** nama stasiun/lokasi (tap → pilih stasiun), indikator Online/Offline, waktu "Diperbarui X menit lalu", tombol refresh.
2. **Kartu cuaca utama:** ikon kondisi besar, suhu saat ini, kondisi (mis. "Berawan"), *feels like*, suhu min/maks hari ini. Latar gradien dinamis sesuai kondisi & waktu (siang/malam).
3. **Strip prakiraan per jam** (horizontal scroll, 24 jam): jam, ikon, suhu, peluang hujan.
4. **Grid 6 kartu data sensor real-time:** Suhu, Kelembapan, Kecepatan Angin, Tekanan Udara, Intensitas Cahaya, Status Hujan. Tap kartu → buka tab Grafik dengan parameter terpilih.
5. **Kartu ringkasan/insight:** teks otomatis, contoh "Kemungkinan hujan sore hari, bawa payung", "Indeks panas tinggi, hindari aktivitas luar siang hari". Dihasilkan di klien dari data + aturan sederhana.
6. **Prakiraan 3 hari ke depan** (ringkas, tombol "Lihat 7 hari" → tab Prakiraan).
7. **Pull-to-refresh** dan auto-refresh tiap `refreshIntervalSec` (default 30 detik) saat app foreground.

Status UI wajib: loading (skeleton/shimmer), error + tombol retry, offline (banner + data cache terakhir), stasiun offline.

### 7.5 Prakiraan (FR-FCST)
- Daftar **7 hari**: tanggal/hari, ikon, suhu min–maks (bar rentang), peluang hujan, kelembapan.
- Tap hari → bottom sheet / halaman detail: tekanan, angin, kelembapan, peluang hujan, ringkasan.
- **Tab per jam** (48 jam) dengan grafik suhu + peluang hujan.
- **Date picker:** pengguna memilih tanggal untuk melihat prakiraan (sesuai jurnal: user set tanggal → forecast).
- Label sumber & versi model di footer kecil ("Model lokal v…, diperbarui …").
- Tombol **"Perbarui model"** (retrain on-demand) — tampil untuk role admin saja, memanggil `POST /model/retrain` dengan indikator progres.

### 7.6 Grafik Sensor (FR-CHART)
- Pilih parameter (chips): Suhu, Kelembapan, Angin, Tekanan, Cahaya, Hujan.
- Pilih rentang: 1 jam, 24 jam, 7 hari, 30 hari.
- Line chart (`fl_chart`) dengan tooltip, nilai min/maks/rata-rata di atas chart.
- Overlay opsional: **Aktual vs Prediksi** (seperti Fig. 15–18 di jurnal).
- Opsi tampilan tabel.
- (Nice to have) Perbandingan sensor lokal vs forecast eksternal.

### 7.7 Pilih Stasiun / Lokasi (FR-STN)
- Pencarian stasiun by nama; daftar urut jarak (pakai GPS).
- Tampilan peta opsional (`flutter_map` + OpenStreetMap, tanpa API key).
- Simpan stasiun favorit; stasiun terpilih disimpan di `AppSettings`.
- Halaman detail stasiun: lokasi, status, daftar sensor, waktu data terakhir.

### 7.8 Peringatan & Notifikasi (FR-ALERT)
- Notifikasi lokal ketika parameter melewati ambang batas (default: suhu > 35 °C, angin > 10 m/s, hujan terdeteksi, penurunan tekanan > 3 hPa/3 jam).
- Dua mekanisme: (a) saat app foreground, dari polling; (b) background via `workmanager` tiap ±15 menit.
- Halaman **Riwayat Peringatan** (list, tandai sudah dibaca, hapus).
- Pengaturan ambang batas per parameter dan toggle per jenis peringatan.
- Jangan mengirim notifikasi duplikat: cooldown 30 menit per jenis peringatan.
- (Future) Push notification FCM dari backend.

### 7.9 Pengaturan (FR-SET)
- Satuan: suhu (°C/°F), angin (m/s, km/h, knot), tekanan (hPa, mmHg).
- Tema: terang / gelap / ikuti sistem (dark mode).
- Interval refresh: 15 / 30 / 60 detik.
- Notifikasi on/off + ambang batas.
- Profil: ubah nama, ganti password.
- Bahasa: Indonesia (default), English (opsional, siapkan `intl`/ARB).
- Tentang aplikasi: versi, info proyek, daftar perangkat keras, tautan repositori.

### 7.10 Fitur Tambahan yang Lazim di Aplikasi Cuaca (prioritas rendah)
- Indeks UV/ panas (heat index dihitung dari suhu + kelembapan).
- Waktu matahari terbit/terbenam (hitung lokal berdasarkan koordinat; package `sunrise_sunset_calc`).
- Fase/arah angin (jika sensor arah tersedia; jika tidak, sembunyikan).
- Widget homescreen Android (`home_widget`).
- Bagikan ringkasan cuaca (`share_plus`).
- Ekspor data riwayat ke CSV.

---

## 8. Non-Functional Requirements

- **Performa:** start-up < 3 detik; respons API p95 < 1 detik di jaringan normal.
- **Offline:** cache data terakhir (current, forecast, history 24 jam); tampilkan banner "Mode offline".
- **Keamanan:** HTTPS, JWT, simpan token di secure storage, jangan hardcode API key; base URL via `--dart-define`.
- **Aksesibilitas:** kontras cukup di light/dark, ukuran teks mengikuti sistem, label semantik pada ikon cuaca.
- **Kompatibilitas:** Android 5.0+ (API 21+).
- **Kualitas kode:** `flutter analyze` bersih, lint `flutter_lints`, unit test untuk repository, mapper, dan aturan alert; widget test untuk layar Dashboard.
- **Error handling:** pemetaan error jaringan/timeout/401/5xx ke pesan ramah dalam Bahasa Indonesia; interceptor Dio untuk refresh token.

---

## 9. Backend & ML (Rancangan Minimal)

**Backend:** FastAPI + MySQL (atau PostgreSQL). Tabel utama:
- `users(id, name, email, password_hash, role, created_at)`
- `stations(id, name, lat, lng, device_key_hash)`
- `sensor_readings(id, station_id, ts, temperature_c, humidity_pct, pressure_hpa, wind_speed_ms, light_lux, rain_detected, rain_intensity_pct)` — index `(station_id, ts)`
- `forecasts(id, station_id, generated_at, target_time, granularity, payload_json, model_version)`
- `alerts(id, station_id, type, severity, message, created_at)`
- `otp_codes(id, email, code_hash, purpose, expires_at)`

**ML (mengacu jurnal):**
- Model: `RandomForestRegressor` (n_estimators = 100), split 80/20.
- Target: suhu, kelembapan, kecepatan angin, tekanan.
- Fitur: hari, bulan, tahun, + riwayat sensor (lag), kondisi cuaca ter-label-encode.
- Data awal: historis Visual Crossing (harian) + data sensor lokal yang terus bertambah.
- "Incremental learning" = **retraining berkala** (mis. harian pukul 02.00 WIB, atau on-demand) memakai gabungan data lama + baru, lalu versi model disimpan (`model_version`).
- Metrik evaluasi: MAE, RMSE, R² dicatat per retraining.

> Catatan akademis: karena data lokal awal masih sedikit, dokumentasikan perbandingan akurasi model vs data sensor aktual selama minimal beberapa hari untuk laporan tugas akhir.

---

## 10. Mock Mode (Penting untuk Pengembangan)

Aplikasi harus bisa berjalan **tanpa backend**:
- Flag `--dart-define=USE_MOCK=true`.
- Buat `MockWeatherRepository` yang menghasilkan data realistis (suhu 24–34 °C, kelembapan 55–90%, angin 0–8 m/s, tekanan 1005–1013 hPa, hujan acak) dan forecast 7 hari / 48 jam.
- Repository berupa interface (`WeatherRepository`) dengan dua implementasi: `RemoteWeatherRepository` (Dio) dan `MockWeatherRepository`, dipilih lewat Riverpod provider.
- Sediakan simulasi stasiun offline dan error untuk menguji UI state.

---

## 11. Desain UI (Panduan)

- Material 3, `ColorScheme.fromSeed` (seed biru langit `#2196F3`), light & dark.
- Latar kartu utama berubah per kondisi: cerah (biru–kuning), berawan (abu–biru), hujan (biru gelap), malam (navy).
- Tipografi: Google Fonts (`Poppins` atau `Inter`), suhu utama ukuran besar (≥ 64 sp).
- Bahasa UI: **Bahasa Indonesia**.
- Ikon: konsisten satu set; sediakan ikon siang/malam.
- Layout responsif untuk lebar 360–430 dp; hindari overflow pada layar kecil.

---

## 12. Rencana Implementasi (Milestone)

| # | Milestone | Deliverable |
|---|---|---|
| M1 | Setup proyek | Struktur folder, tema, router, DI, flavor/dart-define, mock repository |
| M2 | Dashboard | Layar Beranda lengkap dengan mock data + semua state UI |
| M3 | Forecast | 7 hari + per jam + detail + date picker |
| M4 | Grafik | Chart multi-parameter + rentang waktu |
| M5 | Auth | Register/OTP/Login/Reset + token handling (mock lalu real) |
| M6 | Stasiun | Pencarian/pemilihan stasiun, GPS, favorit |
| M7 | Alert | Notifikasi lokal, ambang batas, riwayat, background task |
| M8 | Settings | Unit, tema, profil, tentang |
| M9 | Integrasi | Ganti ke `RemoteWeatherRepository`, uji dengan backend nyata |
| M10 | Polish & test | Unit/widget test, perbaikan UI, build APK release |

---

## 13. Acceptance Criteria

1. Dashboard menampilkan 6 parameter sensor, kondisi hari ini, strip 24 jam, dan ringkasan 3 hari; data diperbarui otomatis dan lewat pull-to-refresh.
2. Tab Prakiraan menampilkan 7 hari dan 48 jam, serta dapat memilih tanggal tertentu.
3. Grafik dapat menampilkan setiap parameter untuk 1 jam, 24 jam, 7 hari, dan 30 hari.
4. Notifikasi muncul saat ambang batas terlampaui, tanpa duplikat dalam 30 menit.
5. Pengguna dapat register (OTP), login, reset password, dan logout.
6. Pergantian satuan dan tema langsung berlaku di seluruh app dan tersimpan setelah app ditutup.
7. Aplikasi berjalan penuh dalam mock mode, dan berpindah ke backend nyata hanya dengan mengubah konfigurasi.
8. Tidak ada crash saat jaringan putus, stasiun offline, atau respons API tidak valid.
9. `flutter analyze` tanpa error dan `flutter build apk --release` berhasil.

---

## 14. Asumsi & Pertanyaan Terbuka

- Koneksi ESP32 → backend memakai Wi-Fi (bukan LoRa). Jika dosen mensyaratkan LoRa, tambahkan node LoRa Arduino/ESP32 → gateway ESP32 yang meneruskan ke backend dengan kontrak payload yang sama (bagian 4).
- Arah angin tidak tersedia (anemometer biasa hanya mengukur kecepatan) → field `wind_direction_deg` nullable.
- Intensitas cahaya dari LDR bersifat relatif; satuan tampilan bisa persen jika tidak dikalibrasi ke lux.
- Auth bisa disederhanakan (mode tamu) bila waktu terbatas.
- Hosting backend (VPS / Railway / Render / lokal di jaringan kampus) belum ditentukan; aplikasi hanya butuh `BASE_URL`.

---

## 15. Instruksi untuk Coding Agent

1. Mulai dari **M1–M2** dengan **mock mode**; jangan menunggu backend.
2. Ikuti struktur folder, package, dan kontrak API di dokumen ini; jika ada ambiguitas, pilih opsi paling sederhana dan catat di `DECISIONS.md`.
3. Semua teks UI dalam Bahasa Indonesia, kode dan komentar dalam Bahasa Inggris.
4. Pisahkan layer: UI tidak boleh memanggil Dio langsung, selalu lewat repository.
5. Setiap milestone selesai harus dapat dijalankan (`flutter run`) dan lulus `flutter analyze`.
6. Buat `README.md` berisi cara menjalankan (termasuk `--dart-define=USE_MOCK=true` dan `BASE_URL=...`).
