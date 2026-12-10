/*
 * Weather Station IoT - GATEWAY / RECEIVER (Pure ESP32 + ESP-NOW + Firebase Realtime Database)
 *
 * Tugas ESP32 ini:
 *   1. Menerima paket data sensor dari ESP32 Sensor Sender via ESP-NOW (tanpa LoRa).
 *   2. Mengubah data menjadi JSON yang 100% cocok dengan model CurrentWeather di Flutter.
 *   3. Mengirim langsung ke Firebase Realtime Database via HTTPS REST (tanpa backend API):
 *      - PUT  <FIREBASE_DB_URL>/stations/STN-001/current.json  (update tiap paket masuk)
 *      - POST <FIREBASE_DB_URL>/stations/STN-001/history.json  (simpan riwayat tiap 60 detik)
 *
 * Library yang dibutuhkan:
 *   - TIDAK ADA library tambahan! Semua (WiFi.h, esp_now.h, WiFiClientSecure.h,
 *     HTTPClient.h, time.h) sudah bawaan board ESP32 di Arduino IDE.
 *
 * Wiring:
 *   - Tidak perlu kabel sensor/LoRa apa pun! Cukup colok USB ke laptop / adaptor.
 */

#include <WiFi.h>
#include <esp_now.h>
#include <esp_idf_version.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <time.h>

// ===================== KONFIGURASI WI-FI & FIREBASE =====================
// Sudah aktif ke Firebase! Tinggal isi WIFI_SSID & WIFI_PASS kamu di bawah.
#define ENABLE_FIREBASE   true

const char* WIFI_SSID       = "POCOF5";
const char* WIFI_PASS       = "12345678";

// URL Firebase Realtime Database project esiot2026-bfdd2 (Singapore)
const char* FIREBASE_DB_URL = "https://esiot2026-bfdd2-default-rtdb.asia-southeast1.firebasedatabase.app";

// Opsional: Database Secret / Auth Token (kosongkan "" jika RTDB masih dalam Test Mode)
const char* FIREBASE_AUTH   = "";

const char* STATION_NAME    = "Stasiun Cuaca ESP32";

// Interval simpan ke node /history (default 60 detik agar database tidak terlalu cepat penuh)
const unsigned long HISTORY_INTERVAL_MS = 60000;

// Konfigurasi waktu NTP (WIB = UTC+7)
const char* NTP_SERVER    = "pool.ntp.org";
const long  GMT_OFFSET_S  = 7 * 3600;
const int   DAYLIGHT_S    = 0;

// ===================== STRUKTUR PAKET ESP-NOW ===============
// Harus identik dengan ESP32 Sensor Sender!
typedef struct WeatherPacket {
  char stationId[16];
  float temperatureC;
  float humidityPct;
  float pressureHpa;
  float windSpeedMs;
  long lightLux;
  bool rainDetected;
  int rainIntensityPct;
} WeatherPacket;

WeatherPacket latestPacket;
volatile bool hasNewPacket = false;
unsigned long lastHistoryPushMs = 0;

// Callback saat menerima data via ESP-NOW (kompatibel Arduino-ESP32 v2.x & v3.x)
#if ESP_IDF_VERSION_MAJOR >= 5
void onDataRecv(const esp_now_recv_info_t *info, const uint8_t *incomingData, int len) {
#else
void onDataRecv(const uint8_t *mac, const uint8_t *incomingData, int len) {
#endif
  if (len == sizeof(WeatherPacket)) {
    memcpy(&latestPacket, incomingData, sizeof(WeatherPacket));
    hasNewPacket = true;
  }
}

void onWiFiEvent(WiFiEvent_t event, WiFiEventInfo_t info) {
  if (event == ARDUINO_EVENT_WIFI_STA_DISCONNECTED) {
    Serial.print("\n[Wi-Fi Disconnected] Reason code: ");
    Serial.println(info.wifi_sta_disconnected.reason);
  }
}

void connectWiFi() {
  if (!ENABLE_FIREBASE) return;
  if (WiFi.status() == WL_CONNECTED) return;

  Serial.print("Menghubungkan ke Wi-Fi \"");
  Serial.print(WIFI_SSID);
  Serial.print("\"");

  WiFi.begin(WIFI_SSID, WIFI_PASS);
  WiFi.setAutoReconnect(false); // Harus dipanggil SETELAH WiFi.begin() di ESP32 Core v3.x

  unsigned long start = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - start < 15000) {
    delay(500);
    Serial.print(".");
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.print("\n[OK] Wi-Fi terhubung! IP: ");
    Serial.print(WiFi.localIP());
    Serial.print(" | Channel Wi-Fi: ");
    Serial.println(WiFi.channel());
    configTime(GMT_OFFSET_S, DAYLIGHT_S, NTP_SERVER);
  } else {
    WiFi.disconnect(false, false);
    Serial.println("\n[WARN] Gagal konek Wi-Fi!");
    Serial.println("       Reason 201 = SSID tidak ditemukan / hotspot 5GHz (ESP32 hanya 2.4GHz).");
    Serial.println("       Reason 15/202/204 = Password salah atau enkripsi WPA3-only.");
  }
}

String getIsoTimestamp() {
  struct tm timeinfo;
  if (getLocalTime(&timeinfo, 1000)) {
    char buf[32];
    strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%S+07:00", &timeinfo);
    return String(buf);
  }
  return "1970-01-01T00:00:00+07:00";
}

// Susun JSON sesuai model CurrentWeather di Flutter (predict/lib/shared/models/current_weather.dart)
String buildFirebaseJson(const WeatherPacket &d) {
  String ts = ENABLE_FIREBASE ? getIsoTimestamp() : "2026-12-10T00:00:00+07:00";
  char json[384];
  snprintf(
    json,
    sizeof(json),
    "{\"station_id\":\"%s\",\"station_name\":\"%s\",\"is_online\":true,"
    "\"updated_at\":\"%s\",\"temperature_c\":%.2f,\"humidity_pct\":%.2f,"
    "\"pressure_hpa\":%.2f,\"wind_speed_ms\":%.2f,\"light_lux\":%ld,"
    "\"rain_detected\":%s,\"rain_intensity_pct\":%d}",
    d.stationId,
    STATION_NAME,
    ts.c_str(),
    d.temperatureC,
    d.humidityPct,
    d.pressureHpa,
    d.windSpeedMs,
    d.lightLux,
    d.rainDetected ? "true" : "false",
    d.rainIntensityPct
  );
  return String(json);
}

String buildFirebaseUrl(const String &path) {
  String url = String(FIREBASE_DB_URL) + path;
  if (strlen(FIREBASE_AUTH) > 0) {
    url += "?auth=" + String(FIREBASE_AUTH);
  }
  return url;
}

bool sendToFirebase(const String &method, const String &path, const String &jsonPayload) {
  WiFiClientSecure client;
  client.setInsecure(); // Skip verifikasi sertifikat root CA agar simpel di ESP32

  HTTPClient http;
  String url = buildFirebaseUrl(path);

  if (!http.begin(client, url)) {
    Serial.println("[FIREBASE ERROR] Gagal memulai koneksi HTTPS.");
    return false;
  }

  http.addHeader("Content-Type", "application/json");

  int httpCode = (method == "PUT") ? http.PUT(jsonPayload) : http.POST(jsonPayload);
  if (httpCode > 0) {
    Serial.print("[FIREBASE "); Serial.print(method);
    Serial.print(" "); Serial.print(path);
    Serial.print("] HTTP "); Serial.println(httpCode);
    http.end();
    return (httpCode >= 200 && httpCode < 300);
  } else {
    Serial.print("[FIREBASE ERROR] ");
    Serial.println(http.errorToString(httpCode));
    http.end();
    return false;
  }
}

void pushWeatherToFirebase(const WeatherPacket &d, const String &jsonPayload) {
  if (!ENABLE_FIREBASE) {
    Serial.println("[INFO] ENABLE_FIREBASE = false (mode tes ESP-NOW saja, belum kirim ke Firebase).");
    return;
  }

  if (WiFi.status() != WL_CONNECTED) {
    connectWiFi();
    if (WiFi.status() != WL_CONNECTED) return;
  }

  String basePath = "/stations/" + String(d.stationId);

  // 1. Update data cuaca terbaru (/current.json)
  sendToFirebase("PUT", basePath + "/current.json", jsonPayload);

  // 2. Simpan ke riwayat (/history.json) setiap HISTORY_INTERVAL_MS (60 detik)
  unsigned long now = millis();
  if (lastHistoryPushMs == 0 || (now - lastHistoryPushMs >= HISTORY_INTERVAL_MS)) {
    if (sendToFirebase("POST", basePath + "/history.json", jsonPayload)) {
      lastHistoryPushMs = now;
    }
  }
}

void setup() {
  Serial.begin(115200);
  delay(500);
  Serial.println("\n=== CuacaKu IoT - ESP32 GATEWAY RECEIVER (ESP-NOW -> Firebase) ===");

  // Reset konfigurasi Wi-Fi tersimpan di flash agar tidak memicu bug "wifi:Set status to INIT"
  WiFi.persistent(false);
  WiFi.onEvent(onWiFiEvent);
  WiFi.mode(WIFI_STA);
  WiFi.disconnect(true, true);
  delay(200);
  WiFi.setSleep(false);

  // 1. Koneksi Wi-Fi (jika ENABLE_FIREBASE = true)
  connectWiFi();

  Serial.print("MAC Address Receiver: ");
  Serial.println(WiFi.macAddress());

  // 2. Inisialisasi ESP-NOW
  if (esp_now_init() != ESP_OK) {
    Serial.println("[ERROR] Gagal inisialisasi ESP-NOW!");
    while (true) {
      delay(1000);
    }
  }

  esp_now_register_recv_cb(onDataRecv);
  Serial.println("[OK] ESP32 Receiver siap menerima data cuaca via ESP-NOW...\n");
}

void loop() {
  if (!hasNewPacket) {
    return;
  }

  // Ambil salinan paket terbaru
  WeatherPacket data;
  memcpy(&data, &latestPacket, sizeof(WeatherPacket));
  hasNewPacket = false;

  Serial.println("==================================================");
  Serial.println("<< Data Cuaca Diterima via ESP-NOW:");
  Serial.print("  Stasiun    : "); Serial.println(data.stationId);
  Serial.print("  Suhu       : "); Serial.print(data.temperatureC, 2); Serial.println(" C");
  Serial.print("  Kelembapan : "); Serial.print(data.humidityPct, 2); Serial.println(" %");
  Serial.print("  Tekanan    : "); Serial.print(data.pressureHpa, 2); Serial.println(" hPa");
  Serial.print("  Angin      : "); Serial.print(data.windSpeedMs, 2); Serial.println(" m/s");
  Serial.print("  Cahaya     : "); Serial.print(data.lightLux); Serial.println(" lux");
  Serial.print("  Hujan      : "); Serial.print(data.rainDetected ? "YA" : "TIDAK");
  Serial.print(" ("); Serial.print(data.rainIntensityPct); Serial.println("%)");

  // Buat JSON sesuai model CurrentWeather Flutter
  String jsonPayload = buildFirebaseJson(data);
  Serial.print("JSON       : "); Serial.println(jsonPayload);

  // Kirim langsung ke Firebase Realtime Database
  pushWeatherToFirebase(data, jsonPayload);
}
