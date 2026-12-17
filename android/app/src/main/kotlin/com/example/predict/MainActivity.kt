package com.example.predict

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val updaterChannel = "com.example.predict/updater"
    private val monitorChannel = "com.example.predict/background_monitor"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCacheDir" -> {
                        val dir = externalCacheDir ?: cacheDir
                        result.success(dir.absolutePath)
                    }
                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrEmpty()) {
                            result.error("INVALID_ARG", "filePath is required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(filePath)
                            if (!file.exists()) {
                                result.error("NOT_FOUND", "APK file not found", null)
                                return@setMethodCallHandler
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                !packageManager.canRequestPackageInstalls()
                            ) {
                                val settingsIntent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(settingsIntent)
                                result.success("PERMISSION_REQUIRED")
                                return@setMethodCallHandler
                            }

                            val apkUri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(
                                    apkUri,
                                    "application/vnd.android.package-archive"
                                )
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(installIntent)
                            result.success("INSTALLER_OPENED")
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", e.localizedMessage, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, monitorChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncConfig" -> {
                        try {
                            val enabled = call.argument<Boolean>("enabled") ?: false
                            val firebaseUrl = call.argument<String>("firebaseUrl") ?: ""
                            val stationId = call.argument<String>("stationId") ?: "STN-001"
                            val tempHigh = (call.argument<Number>("tempHighC") ?: 35.0).toFloat()
                            val windHigh = (call.argument<Number>("windHighMs") ?: 10.0).toFloat()
                            val rainEnabled = call.argument<Boolean>("rainAlertEnabled") ?: true
                            val pressureDrop = (call.argument<Number>("pressureDropHpa") ?: 3.0).toFloat()

                            val prefs = getSharedPreferences(
                                WeatherMonitorService.PREFS_NAME,
                                Context.MODE_PRIVATE
                            )
                            prefs.edit()
                                .putBoolean(WeatherMonitorService.KEY_ENABLED, enabled)
                                .putString(WeatherMonitorService.KEY_FIREBASE_URL, firebaseUrl)
                                .putString(WeatherMonitorService.KEY_STATION_ID, stationId)
                                .putFloat(WeatherMonitorService.KEY_TEMP_HIGH, tempHigh)
                                .putFloat(WeatherMonitorService.KEY_WIND_HIGH, windHigh)
                                .putBoolean(WeatherMonitorService.KEY_RAIN_ENABLED, rainEnabled)
                                .putFloat(WeatherMonitorService.KEY_PRESSURE_DROP, pressureDrop)
                                .apply()

                            if (enabled && firebaseUrl.isNotBlank()) {
                                WeatherMonitorService.startService(applicationContext)
                            } else {
                                WeatherMonitorService.stopService(applicationContext)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("MONITOR_ERROR", e.localizedMessage, null)
                        }
                    }
                    "scheduleTestAlert" -> {
                        try {
                            val delaySec = call.argument<Int>("delaySeconds") ?: 8
                            val intent = Intent(applicationContext, WeatherMonitorService::class.java).apply {
                                action = WeatherMonitorService.ACTION_TEST_ALERT
                                putExtra(WeatherMonitorService.EXTRA_DELAY_SECONDS, delaySec)
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                applicationContext.startForegroundService(intent)
                            } else {
                                applicationContext.startService(intent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("TEST_ALERT_ERROR", e.localizedMessage, null)
                        }
                    }
                    "isRunning" -> {
                        result.success(WeatherMonitorService.isRunning)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
