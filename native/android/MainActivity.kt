package com.nstopup.ns_pay

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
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
                            prefs.edit().putBoolean("monitoring_enabled", true).apply()
                            val intent = Intent(this, PaymentSyncService::class.java)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) ContextCompat.startForegroundService(this, intent)
                            else startService(intent)
                            result.success(true)
                        }
                    }
                    "logout" -> {
                        getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE).edit().clear().apply()
                        stopService(Intent(this, PaymentSyncService::class.java))
                        result.success(true)
                    }
                    "stopMonitoring" -> {
                        getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE).edit()
                            .putBoolean("monitoring_enabled", false).apply()
                        stopService(Intent(this, PaymentSyncService::class.java))
                        result.success(true)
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
