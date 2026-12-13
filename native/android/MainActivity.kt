package com.nstopup.ns_pay

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.nstopup.ns_pay/native"
    private val requestCode = 7412

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCredentials" -> {
                        val prefs = getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE)
                        result.success(mapOf("email" to prefs.getString("user_email", "").orEmpty(), "key" to prefs.getString("device_key", "").orEmpty()))
                    }
                    "getDeviceId" -> result.success(Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID).orEmpty())
                    "saveCredentials" -> {
                        val email = call.argument<String>("email").orEmpty()
                        val key = call.argument<String>("key").orEmpty()
                        if (email.isBlank() || key.isBlank()) {
                            result.error("INVALID_CREDENTIALS", "Email and device key are required", null)
                        } else {
                            getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE).edit()
                                .putString("user_email", email)
                                .putString("device_key", key)
                                .apply()
                            result.success(true)
                        }
                    }
                    "requestSmsPermissions" -> {
                        val permissions = mutableListOf(
                            Manifest.permission.RECEIVE_SMS,
                            Manifest.permission.READ_SMS
                        )
                        if (Build.VERSION.SDK_INT >= 33) permissions.add(Manifest.permission.POST_NOTIFICATIONS)
                        val missing = permissions.filter {
                            ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED
                        }
                        if (missing.isEmpty()) result.success(true)
                        else {
                            ActivityCompat.requestPermissions(this, missing.toTypedArray(), requestCode)
                            result.success(false)
                        }
                    }
                    "startMonitoring" -> {
                        val prefs = getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE)
                        val email = prefs.getString("user_email", "").orEmpty()
                        val key = prefs.getString("device_key", "").orEmpty()
                        val hasSms = ContextCompat.checkSelfPermission(this, Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED
                        if (email.isBlank() || key.isBlank()) {
                            result.error("NOT_CONNECTED", "Connect your device first", null)
                        } else if (!hasSms) {
                            result.error("PERMISSION_REQUIRED", "Grant SMS permission first", null)
                        } else {
                            // No foreground service: the manifest SMS receiver
                            // wakes the app per payment SMS, and a 15-minute
                            // inexact alarm retries anything pending.
                            prefs.edit().putBoolean("monitoring_enabled", true).apply()
                            PaymentSync.scheduleRetry(this)
                            PaymentSync.syncPendingAsync(this)
                            result.success(true)
                        }
                    }
                    "logout" -> {
                        PaymentSync.cancelRetry(this)
                        getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE).edit().clear().apply()
                        result.success(true)
                    }
                    "stopMonitoring" -> {
                        getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE).edit()
                            .putBoolean("monitoring_enabled", false).apply()
                        PaymentSync.cancelRetry(this)
                        result.success(true)
                    }
                    "syncNow" -> {
                        PaymentSync.syncPendingAsync(this)
                        result.success(true)
                    }
                    "isBatteryExempt" -> {
                        val power = getSystemService(POWER_SERVICE) as? PowerManager
                        result.success(
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                power?.isIgnoringBatteryOptimizations(packageName) ?: true
                            } else true
                        )
                    }
                    "requestBatteryExemption" -> {
                        try {
                            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                                result.success(true)
                            } catch (e2: Exception) {
                                result.error("BATTERY_SETTINGS", "Could not open battery settings", null)
                            }
                        }
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url").orEmpty()
                        if (url.isBlank()) {
                            result.error("INVALID_URL", "URL is required", null)
                        } else {
                            try {
                                startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("OPEN_FAILED", "No app found to open this link", null)
                            }
                        }
                    }
                    "getSmsRecords" -> result.success(PaymentSms(this).getRecords())
                    "clearSmsRecords" -> {
                        PaymentSms(this).clearRecords()
                        result.success(true)
                    }
                    "isMonitoring" -> result.success(
                        getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE).getBoolean("monitoring_enabled", false)
                    )
                    else -> result.notImplemented()
                }
            }
    }
}
