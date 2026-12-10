/*
 * Weather Station IoT - SENDER / SENSOR NODE (Pure ESP32 + ESP-NOW, Tanpa LoRa)
 *
 * Sensor yang terhubung:
 *   1. DHT22       -> Suhu (C) & Kelembapan (%)
 *   2. BMP180      -> Tekanan Udara (hPa)
 *   3. Rain Sensor -> Deteksi Hujan (bool) & Intensitas Hujan (%)
 *   4. LDR         -> Estimasi Intensitas Cahaya (lux)
 *   5. Anemometer  -> Kecepatan Angin (m/s) via Interrupt Pulsa
 *
 * Library yang wajib di-install di Arduino IDE (Library Manager):
 *   - DHT sensor library (by Adafruit) + Adafruit Unified Sensor
 *   - Adafruit BMP085 Library (by Adafruit) -> kompatibel penuh dengan BMP180
 *   (WiFi.h & esp_now.h sudah bawaan board ESP32)
 *
 * Wiring Pin ESP32 Sender:
 *   [BMP180 - I2C]
 *     VCC -> 3.3V | GND -> GND
 *     SDA -> GPIO 21 | SCL -> GPIO 22
 *
 *   [DHT22]
 *     VCC -> 3.3V | GND -> GND | DATA -> GPIO 4
 *
 *   [Rain Sensor FC-37 / YL-83]
 *     VCC -> 3.3V | GND -> GND
 *     AO  -> GPIO 34 (ADC1 - aman saat Wi-Fi/ESP-NOW aktif)
 *     DO  -> GPIO 27 (Digital)
 *
 *   [LDR (Modul LDR atau LDR + Resistor 10k)]
 *     VCC -> 3.3V | GND -> GND
 *     AO  -> GPIO 35 (ADC1 - aman saat Wi-Fi/ESP-NOW aktif)
 *
 *   [Anemometer (Output Pulsa / Reed Switch / Hall Effect)]
 *     SIG -> GPIO 32 (Interrupt INPUT_PULLUP)
 *     GND -> GND (dan VCC sesuai spesifikasi sensor jika pakai Hall Effect)
 */

#include <WiFi.h>
#include <esp_now.h>
#include <esp_wifi.h>
#include <esp_idf_version.h>
#include <Wire.h>
#include <DHT.h>
#include <Adafruit_BMP085.h>

// ===================== KONFIGURASI UMUM =====================
#define STATION_ID        "STN-001"
#define SEND_INTERVAL_MS  5000      // Kirim data tiap 5 detik

// Jika ESP32 Receiver terhubung ke Wi-Fi router (ENABLE_WIFI_POST = true),
// isi NAMA_WIFI_ROUTER sama dengan di Receiver agar channel ESP-NOW otomatis sinkron!
// Jika baru tes ESP-NOW saja tanpa router, biarkan kosong "".
const char* ROUTER_SSID_FOR_CHANNEL = "POCOF5";

// Alamat broadcast ESP-NOW (tidak perlu hardcode MAC Address)
uint8_t broadcastAddress[] = {0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF};

// ===================== PIN SENSOR ===========================
#define PIN_DHT           4
#define DHT_TYPE          DHT22

#define PIN_RAIN_AO       34        // ADC1 (Input Only)
#define PIN_RAIN_DO       27        // LOW = hujan terdeteksi

#define PIN_LDR_AO        35        // ADC1 (Input Only)
#define LDR_INVERT        true     // Ubah ke true jika nilai LDR makin kecil saat makin terang

#define PIN_ANEMOMETER    13        // Mendukung INPUT_PULLUP & Interrupt
#define ANEMOMETER_FACTOR 0.667f    // m/s per 1 pulsa/detik (sesuaikan datasheet anemometer)

// ===================== STRUKTUR PAKET ESP-NOW ===============
// Harus identik antara ESP32 Sender dan ESP32 Receiver!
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

WeatherPacket packet;

// ===================== OBJEK & VARIABEL =====================
DHT dht(PIN_DHT, DHT_TYPE);
Adafruit_BMP085 bmp;
bool bmpReady = false;

volatile unsigned long pulseCount = 0;
volatile unsigned long lastPulseMicros = 0;

unsigned long lastSendTime = 0;
unsigned long packetCounter = 0;

// Interrupt Service Routine (ISR) untuk Anemometer + debounce 5 ms
void IRAM_ATTR onAnemometerPulse() {
  unsigned long now = micros();
  if (now - lastPulseMicros > 5000) {
    pulseCount++;
    lastPulseMicros = now;
  }
}

// Callback status pengiriman ESP-NOW (kompatibel Arduino-ESP32 v2.x & v3.x)
#if ESP_IDF_VERSION >= ESP_IDF_VERSION_VAL(5, 5, 0)
void onDataSent(const esp_now_send_info_t *tx_info, esp_now_send_status_t status) {
#else
void onDataSent(const uint8_t *mac_addr, esp_now_send_status_t status) {
#endif
  Serial.print("  [ESP-NOW TX] ");
  Serial.println(status == ESP_NOW_SEND_SUCCESS ? "Berhasil terkirim" : "Gagal terkirim");
}

// Cari channel Wi-Fi router agar ESP-NOW Sender & Receiver berada di channel yang sama
int32_t getWiFiChannel(const char *ssid) {
  if (ssid == nullptr || strlen(ssid) == 0) return 0;
  int32_t n = WiFi.scanNetworks();
  for (int32_t i = 0; i < n; i++) {
    if (strcmp(ssid, WiFi.SSID(i).c_str()) == 0) {
      return WiFi.channel(i);
    }
  }
  return 0;
}

void setup() {
  Serial.begin(115200);
  delay(500);
  Serial.println("\n=== CuacaKu IoT - ESP32 SENSOR SENDER (ESP-NOW) ===");

  // 1. Inisialisasi pin sensor
  pinMode(PIN_RAIN_DO, INPUT);
  pinMode(PIN_ANEMOMETER, INPUT_PULLUP);
  attachInterrupt(digitalPinToInterrupt(PIN_ANEMOMETER), onAnemometerPulse, FALLING);
  analogReadResolution(12); // ADC ESP32: 0 - 4095

  // 2. Inisialisasi DHT22
  dht.begin();
  Serial.println("[OK] DHT22 diinisialisasi.");

  // 3. Inisialisasi BMP180 (I2C: SDA=21, SCL=22)
  Wire.begin(22, 23);
  if (bmp.begin()) {
    bmpReady = true;
    Serial.println("[OK] BMP180 terdeteksi.");
  } else {
    bmpReady = false;
    Serial.println("[WARN] BMP180 tidak terdeteksi! Cek kabel SDA(21)/SCL(22). Tekanan dikirim 0.");
  }

  // 4. Inisialisasi Wi-Fi Station & ESP-NOW
  WiFi.mode(WIFI_STA);
  WiFi.disconnect();

  int32_t channel = getWiFiChannel(ROUTER_SSID_FOR_CHANNEL);
  if (channel > 0) {
    esp_wifi_set_promiscuous(true);
    esp_wifi_set_channel(channel, WIFI_SECOND_CHAN_NONE);
    esp_wifi_set_promiscuous(false);
    Serial.print("[OK] Channel ESP-NOW disinkronkan ke Wi-Fi Channel: ");
    Serial.println(channel);
  }

  if (esp_now_init() != ESP_OK) {
    Serial.println("[ERROR] Gagal inisialisasi ESP-NOW!");
    while (true) {
      delay(1000);
    }
  }

  esp_now_register_send_cb(onDataSent);

  esp_now_peer_info_t peerInfo;
  memset(&peerInfo, 0, sizeof(peerInfo));
  memcpy(peerInfo.peer_addr, broadcastAddress, 6);
  peerInfo.channel = 0; // Gunakan channel radio saat ini
  peerInfo.encrypt = false;

  if (esp_now_add_peer(&peerInfo) != ESP_OK) {
    Serial.println("[ERROR] Gagal menambahkan peer ESP-NOW!");
    while (true) {
      delay(1000);
    }
  }

  Serial.println("[OK] ESP32 Sensor Sender siap mengirim data cuaca via ESP-NOW!\n");
  lastSendTime = millis();
}

void loop() {
  unsigned long now = millis();
  if (now - lastSendTime < SEND_INTERVAL_MS) {
    return;
  }

  float elapsedSec = (now - lastSendTime) / 1000.0f;
  lastSendTime = now;

  // --- 1. Baca Anemometer ---
  noInterrupts();
  unsigned long pulses = pulseCount;
  pulseCount = 0;
  interrupts();

  float windSpeedMs = (elapsedSec > 0.0f) ? ((pulses / elapsedSec) * ANEMOMETER_FACTOR) : 0.0f;

  // --- 2. Baca DHT22 ---
  float tempC = dht.readTemperature();
  float humPct = dht.readHumidity();

  if (isnan(tempC) || isnan(humPct)) {
    Serial.println("[WARN] Gagal membaca DHT22! Fallback ke suhu BMP180 / 0.");
    tempC = bmpReady ? bmp.readTemperature() : 0.0f;
    humPct = 0.0f;
  }

  // --- 3. Baca BMP180 ---
  float pressureHpa = bmpReady ? (bmp.readPressure() / 100.0f) : 0.0f;

  // --- 4. Baca Rain Sensor ---
  int rainRaw = analogRead(PIN_RAIN_AO);
  int rainIntensityPct = map(constrain(rainRaw, 0, 4095), 4095, 0, 0, 100);
  bool rainDetected = (digitalRead(PIN_RAIN_DO) == LOW) || (rainIntensityPct >= 20);

  // --- 5. Baca LDR ---
  int ldrRaw = analogRead(PIN_LDR_AO);
  int ldrAdjusted = LDR_INVERT ? (4095 - ldrRaw) : ldrRaw;
  long lightLux = map(constrain(ldrAdjusted, 0, 4095), 0, 4095, 0, 100000);

  // --- 6. Isi struct paket ---
  memset(&packet, 0, sizeof(packet));
  strncpy(packet.stationId, STATION_ID, sizeof(packet.stationId) - 1);
  packet.temperatureC     = tempC;
  packet.humidityPct      = humPct;
  packet.pressureHpa      = pressureHpa;
  packet.windSpeedMs      = windSpeedMs;
  packet.lightLux         = lightLux;
  packet.rainDetected     = rainDetected;
  packet.rainIntensityPct = rainIntensityPct;

  // --- 7. Kirim via ESP-NOW ---
  packetCounter++;
  Serial.println("--------------------------------------------------");
  Serial.print("Paket #"); Serial.println(packetCounter);
  Serial.print("  Suhu       : "); Serial.print(packet.temperatureC, 2); Serial.println(" C");
  Serial.print("  Kelembapan : "); Serial.print(packet.humidityPct, 2); Serial.println(" %");
  Serial.print("  Tekanan    : "); Serial.print(packet.pressureHpa, 2); Serial.println(" hPa");
  Serial.print("  Angin      : "); Serial.print(packet.windSpeedMs, 2); Serial.print(" m/s ("); Serial.print(pulses); Serial.println(" pulsa)");
  Serial.print("  Cahaya     : "); Serial.print(packet.lightLux); Serial.print(" lux (ADC="); Serial.print(ldrRaw); Serial.println(")");
  Serial.print("  Hujan      : "); Serial.print(packet.rainDetected ? "YA" : "TIDAK"); Serial.print(" ("); Serial.print(packet.rainIntensityPct); Serial.println("%)");

  esp_err_t res = esp_now_send(broadcastAddress, (uint8_t *)&packet, sizeof(packet));
  if (res != ESP_OK) {
    Serial.println("  [ERROR] Gagal memanggil esp_now_send()");
  }
}
