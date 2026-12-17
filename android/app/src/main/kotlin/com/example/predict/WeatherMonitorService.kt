package com.example.predict

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit

class WeatherMonitorService : Service() {

    companion object {
        const val PREFS_NAME = "predict_bg_monitor_prefs"
        const val KEY_ENABLED = "enabled"
        const val KEY_FIREBASE_URL = "firebase_url"
        const val KEY_STATION_ID = "station_id"
        const val KEY_TEMP_HIGH = "temp_high_c"
        const val KEY_WIND_HIGH = "wind_high_ms"
        const val KEY_RAIN_ENABLED = "rain_alert_enabled"
        const val KEY_PRESSURE_DROP = "pressure_drop_hpa"

        const val CHANNEL_MONITOR = "predict_bg_monitor"
        const val CHANNEL_ALERTS = "predict_bg_alerts"
        const val MONITOR_NOTIF_ID = 9001

        const val ACTION_START = "com.example.predict.ACTION_START_MONITOR"
        const val ACTION_STOP = "com.example.predict.ACTION_STOP_MONITOR"
        const val ACTION_TEST_ALERT = "com.example.predict.ACTION_TEST_ALERT"
        const val EXTRA_DELAY_SECONDS = "delay_seconds"

        private const val POLL_INTERVAL_SEC = 10L
        private const val ALERT_COOLDOWN_MS = 5 * 60 * 1000L // 5 menit (reset otomatis saat normal)

        @Volatile
        var isRunning: Boolean = false
            private set

        fun startService(context: Context) {
            val intent = Intent(context, WeatherMonitorService::class.java).apply {
                action = ACTION_START
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stopService(context: Context) {
            val intent = Intent(context, WeatherMonitorService::class.java).apply {
                action = ACTION_STOP
            }
            context.stopService(intent)
        }
    }

    private var scheduler: ScheduledExecutorService? = null
    private val lastFiredMs = HashMap<String, Long>()
    private var referencePressureHpa: Double? = null
    private var lastSummaryText: String = "Memantau sensor ESP32 di latar belakang..."

    override fun onCreate() {
        super.onCreate()
        createChannels()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }

        ensureForeground(lastSummaryText)

        if (intent?.action == ACTION_TEST_ALERT) {
            val delaySec = intent.getIntExtra(EXTRA_DELAY_SECONDS, 8).coerceIn(2, 60)
            val exec = ensureScheduler()
            exec.schedule({
                fireLiveTestAlert()
            }, delaySec.toLong(), TimeUnit.SECONDS)
        }

        startPollingIfNeeded()
        isRunning = true
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        scheduler?.shutdownNow()
        scheduler = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onTaskRemoved(rootIntent: Intent?) {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (prefs.getBoolean(KEY_ENABLED, false)) {
            startService(applicationContext)
        }
        super.onTaskRemoved(rootIntent)
    }

    private fun ensureScheduler(): ScheduledExecutorService {
        val current = scheduler
        if (current != null && !current.isShutdown) return current
        val created = Executors.newSingleThreadScheduledExecutor()
        scheduler = created
        return created
    }

    private fun startPollingIfNeeded() {
        if (scheduler != null && isRunning) return
        val exec = ensureScheduler()
        exec.scheduleWithFixedDelay(
            { pollFirebaseAndEvaluate() },
            2L,
            POLL_INTERVAL_SEC,
            TimeUnit.SECONDS
        )
    }

    private fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val monitorChannel = NotificationChannel(
            CHANNEL_MONITOR,
            "Pemantauan Latar Belakang ESP32",
            NotificationManager.IMPORTANCE_MIN
        ).apply {
            description = "Menjaga pemantauan sensor cuaca ESP32 tetap aktif walau aplikasi ditutup"
            setShowBadge(false)
            setSound(null, null)
            enableVibration(false)
        }

        val alertChannel = NotificationChannel(
            CHANNEL_ALERTS,
            "Peringatan Cuaca Real-Time",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Notifikasi peringatan hujan, suhu tinggi, angin kencang, dan tekanan turun"
            enableVibration(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }

        nm.createNotificationChannel(monitorChannel)
        nm.createNotificationChannel(alertChannel)
    }

    private fun buildOpenAppIntent(): PendingIntent {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getActivity(this, 0, launchIntent, piFlags)
    }

    private fun ensureForeground(contentText: String) {
        val notification = NotificationCompat.Builder(this, CHANNEL_MONITOR)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Predict Future • Pemantauan Aktif")
            .setContentText(contentText)
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setContentIntent(buildOpenAppIntent())
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                MONITOR_NOTIF_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(MONITOR_NOTIF_ID, notification)
        }
    }

    private fun fetchCurrentJson(): JSONObject? {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val baseUrl = (prefs.getString(KEY_FIREBASE_URL, "") ?: "").trimEnd('/')
        val stationId = prefs.getString(KEY_STATION_ID, "STN-001") ?: "STN-001"
        if (baseUrl.isEmpty()) return null

        var conn: HttpURLConnection? = null
        return try {
            val url = URL("$baseUrl/stations/$stationId/current.json")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 8000
                readTimeout = 8000
            }
            if (conn.responseCode in 200..299) {
                val body = BufferedReader(InputStreamReader(conn.inputStream)).use { it.readText() }
                if (body.isNotBlank() && body.trim() != "null") JSONObject(body) else null
            } else {
                null
            }
        } catch (_: Exception) {
            null
        } finally {
            conn?.disconnect()
        }
    }

    private fun pollFirebaseAndEvaluate() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) {
            stopSelf()
            return
        }

        val json = fetchCurrentJson() ?: return

        val stationName = json.optString("station_name", "Stasiun Cuaca ESP32")
        val tempC = json.optDouble("temperature_c", Double.NaN)
        val humPct = json.optDouble("humidity_pct", Double.NaN)
        val presHpa = json.optDouble("pressure_hpa", Double.NaN)
        val windMs = json.optDouble("wind_speed_ms", 0.0)
        val rainDetected = json.optBoolean("rain_detected", false)
        val rainPct = json.optInt("rain_intensity_pct", 0)

        if (!tempC.isNaN() && !humPct.isNaN()) {
            val statusStr = if (rainDetected) "Hujan ($rainPct%)" else "Aktif"
            lastSummaryText = String.format(
                "%.1f°C • %.0f%% • %.1f m/s • %s",
                tempC, humPct, windMs, statusStr
            )
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ongoing = NotificationCompat.Builder(this, CHANNEL_MONITOR)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Predict Future • $stationName")
                .setContentText(lastSummaryText)
                .setOngoing(true)
                .setSilent(true)
                .setPriority(NotificationCompat.PRIORITY_MIN)
                .setContentIntent(buildOpenAppIntent())
                .build()
            nm.notify(MONITOR_NOTIF_ID, ongoing)
        }

        val tempHigh = prefs.getFloat(KEY_TEMP_HIGH, 35f).toDouble()
        val windHigh = prefs.getFloat(KEY_WIND_HIGH, 10f).toDouble()
        val rainEnabled = prefs.getBoolean(KEY_RAIN_ENABLED, true)
        val presDropLimit = prefs.getFloat(KEY_PRESSURE_DROP, 3f).toDouble()

        // 1. Peringatan Hujan (FC-37)
        if (rainEnabled && rainDetected) {
            triggerWithCooldown(
                key = "rain",
                notifId = 9101,
                title = "Hujan Terdeteksi • $stationName",
                message = "Sensor hujan aktif (intensitas $rainPct%). Suhu ${fmt1(tempC)}°C, kelembapan ${fmt0(humPct)}%."
            )
        } else {
            lastFiredMs.remove("rain")
        }

        // 2. Peringatan Suhu Tinggi (DHT22)
        if (!tempC.isNaN() && tempC >= tempHigh) {
            val level = if (tempC >= tempHigh + 3.0) "Suhu Ekstrem" else "Suhu Tinggi"
            triggerWithCooldown(
                key = "temp_high",
                notifId = 9102,
                title = "$level (${fmt1(tempC)}°C)",
                message = "Suhu di $stationName melampaui ambang batas ${fmt1(tempHigh)}°C."
            )
        } else {
            lastFiredMs.remove("temp_high")
        }

        // 3. Peringatan Angin Kencang (Anemometer)
        if (windMs >= windHigh) {
            triggerWithCooldown(
                key = "wind_high",
                notifId = 9103,
                title = "Angin Kencang (${fmt1(windMs)} m/s)",
                message = "Kecepatan angin di $stationName melebihi ambang batas ${fmt1(windHigh)} m/s."
            )
        } else {
            lastFiredMs.remove("wind_high")
        }

        // 4. Peringatan Penurunan Tekanan Udara (BMP180)
        if (!presHpa.isNaN() && presHpa > 800.0) {
            val ref = referencePressureHpa
            if (ref == null) {
                referencePressureHpa = presHpa
            } else {
                val drop = ref - presHpa
                if (drop >= presDropLimit) {
                    triggerWithCooldown(
                        key = "pressure_drop",
                        notifId = 9104,
                        title = "Tekanan Udara Turun Drastis",
                        message = "Tekanan turun ${fmt1(drop)} hPa (${fmt1(presHpa)} hPa). Waspada potensi hujan/badai lokal."
                    )
                } else if (presHpa > ref) {
                    // Naikkan referensi perlahan saat tekanan kembali stabil/naik
                    referencePressureHpa = presHpa
                    lastFiredMs.remove("pressure_drop")
                }
            }
        }
    }

    private fun fireLiveTestAlert() {
        val json = fetchCurrentJson()
        val msg = if (json != null) {
            val t = json.optDouble("temperature_c", 0.0)
            val h = json.optDouble("humidity_pct", 0.0)
            val p = json.optDouble("pressure_hpa", 0.0)
            val w = json.optDouble("wind_speed_ms", 0.0)
            val rain = if (json.optBoolean("rain_detected", false)) "Hujan" else "Kering"
            "Pemantauan latar belakang aktif! Sensor ESP32 live: ${fmt1(t)}°C, ${fmt0(h)}%, ${fmt1(p)} hPa, ${fmt1(w)} m/s ($rain)."
        } else {
            "Notifikasi latar belakang Predict Future berhasil aktif walau aplikasi ditutup!"
        }
        postHighPriorityNotification(
            notifId = 9199,
            title = "Tes Peringatan Cuaca (Latar Belakang)",
            message = msg
        )
    }

    private fun triggerWithCooldown(key: String, notifId: Int, title: String, message: String) {
        val now = System.currentTimeMillis()
        val prev = lastFiredMs[key] ?: 0L
        if (now - prev < ALERT_COOLDOWN_MS) return
        lastFiredMs[key] = now
        postHighPriorityNotification(notifId, title, message)
    }

    private fun postHighPriorityNotification(notifId: Int, title: String, message: String) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notif = NotificationCompat.Builder(this, CHANNEL_ALERTS)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(message)
            .setStyle(NotificationCompat.BigTextStyle().bigText(message))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setAutoCancel(true)
            .setContentIntent(buildOpenAppIntent())
            .build()
        nm.notify(notifId, notif)
    }

    private fun fmt1(v: Double): String = if (v.isNaN()) "-" else String.format("%.1f", v)
    private fun fmt0(v: Double): String = if (v.isNaN()) "-" else String.format("%.0f", v)
}
