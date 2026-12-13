package com.nstopup.ns_pay

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.provider.Telephony
import android.util.Log
import androidx.core.app.NotificationCompat
import java.net.HttpURLConnection
import java.net.URLEncoder
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private const val TAG = "NS_PAY_SMS"
private const val CHANNEL_ID = "ns_pay_payment_alerts"
private const val API_BASE = "https://getway.nstopup.com"
private const val RETRY_REQUEST_CODE = 7414
private const val RETRY_INTERVAL_MS = 15L * 60L * 1000L

class PaymentSms(context: Context) : SQLiteOpenHelper(context, "ns_pay_sms.db", null, 1) {
    companion object {
        const val PREFS = "ns_pay_secure_prefs"
        const val TABLE = "payment_sms"
    }

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE $TABLE (id INTEGER PRIMARY KEY AUTOINCREMENT, sender TEXT NOT NULL, body TEXT NOT NULL, trxid TEXT, received_at TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0)")
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        // Keep existing records; future schema changes must use ALTER TABLE migrations.
    }

    fun save(sender: String, body: String, trx: String): Long {
        val values = ContentValues().apply {
            put("sender", sender); put("body", body); put("trxid", trx)
            put("received_at", SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date()))
            put("synced", 0)
        }
        return writableDatabase.insert(TABLE, null, values)
    }

    @Synchronized fun pending(): List<Map<String, String>> {
        val out = mutableListOf<Map<String, String>>()
        readableDatabase.rawQuery("SELECT id,sender,body,trxid FROM $TABLE WHERE synced=0 ORDER BY id ASC", null).use { c ->
            while (c.moveToNext()) out.add(mapOf(
                "id" to c.getLong(0).toString(), "sender" to c.getString(1),
                "body" to c.getString(2), "trxid" to (c.getString(3) ?: "")
            ))
        }
        return out
    }

    fun markSynced(id: String) {
        writableDatabase.execSQL("UPDATE $TABLE SET synced=1 WHERE id=?", arrayOf(id))
    }

    fun isSynced(id: Long): Boolean {
        readableDatabase.rawQuery("SELECT synced FROM $TABLE WHERE id=?", arrayOf(id.toString())).use { c ->
            return c.moveToFirst() && c.getInt(0) == 1
        }
    }

    fun getRecords(): List<Map<String, Any>> {
        val out = mutableListOf<Map<String, Any>>()
        readableDatabase.rawQuery("SELECT id,sender,body,trxid,received_at,synced FROM $TABLE ORDER BY id DESC LIMIT 200", null).use { c ->
            while (c.moveToNext()) out.add(mapOf(
                "id" to c.getLong(0), "sender" to c.getString(1), "body" to c.getString(2),
                "trxid" to (c.getString(3) ?: ""), "receivedAt" to c.getString(4),
                "synced" to (c.getInt(5) == 1)
            ))
        }
        return out
    }

    fun clearRecords() { writableDatabase.delete(TABLE, null, null) }
}

/**
 * Background sync without any foreground service or persistent notification.
 * Entry points: SMS receiver (immediate), 15-minute inexact alarm retry,
 * boot receiver, and app open (via MethodChannel "syncNow").
 */
object PaymentSync {

    fun isMonitoring(context: Context): Boolean =
        context.getSharedPreferences(PaymentSms.PREFS, Context.MODE_PRIVATE)
            .getBoolean("monitoring_enabled", false)

    /** Uploads every pending record. Returns how many were synced. Blocking: call off the main thread. */
    fun syncPending(context: Context): Int {
        if (!isMonitoring(context)) return 0
        val db = PaymentSms(context)
        var synced = 0
        try {
            for (item in db.pending()) {
                try {
                    if (upload(context, item)) {
                        db.markSynced(item["id"]!!)
                        synced++
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Sync deferred: ${e.message}")
                }
            }
        } finally {
            db.close()
        }
        return synced
    }

    fun syncPendingAsync(context: Context) {
        val appContext = context.applicationContext
        Thread { syncPending(appContext) }.start()
    }

    private fun upload(context: Context, item: Map<String, String>): Boolean {
        val prefs = context.getSharedPreferences(PaymentSms.PREFS, Context.MODE_PRIVATE)
        val email = prefs.getString("user_email", "").orEmpty()
        val key = prefs.getString("device_key", "").orEmpty()
        if (email.isBlank() || key.isBlank()) return false
        val data = listOf(
            "user_email" to email, "device_key" to key,
            "device_ip" to Settings.Secure.getString(context.contentResolver, Settings.Secure.ANDROID_ID).orEmpty(),
            "address" to item["sender"].orEmpty(),
            "message" to item["body"].orEmpty()
        ).joinToString("&") { "${enc(it.first)}=${enc(it.second)}" }
        val connection = (URL("$API_BASE/api/add-data").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"; connectTimeout = 15000; readTimeout = 15000
            doOutput = true; setRequestProperty("Content-Type", "application/x-www-form-urlencoded")
        }
        return try {
            connection.outputStream.use { it.write(data.toByteArray(Charsets.UTF_8)) }
            val response = (if (connection.responseCode in 200..299) connection.inputStream else connection.errorStream)
                ?.bufferedReader()?.use { it.readText() }.orEmpty()
            Regex("\"status\"\\s*:\\s*1").containsMatchIn(response)
        } finally { connection.disconnect() }
    }

    private fun enc(value: String) = URLEncoder.encode(value, "UTF-8")

    private fun retryPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, PaymentRetryReceiver::class.java)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, RETRY_REQUEST_CODE, intent, flags)
    }

    /** Inexact repeating alarm: no exact-alarm permission needed on Android 12-14. */
    fun scheduleRetry(context: Context) {
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        alarm.setInexactRepeating(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            SystemClock.elapsedRealtime() + RETRY_INTERVAL_MS,
            RETRY_INTERVAL_MS,
            retryPendingIntent(context)
        )
    }

    fun cancelRetry(context: Context) {
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        alarm.cancel(retryPendingIntent(context))
    }

    /**
     * The ONLY notification this app posts: one per incoming payment SMS.
     * No ongoing "service is on" notification anywhere.
     */
    fun notifyPayment(context: Context, id: Long, sender: String, body: String, trx: String, synced: Boolean) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= 26) {
            val channel = NotificationChannel(CHANNEL_ID, "Payment SMS alerts", NotificationManager.IMPORTANCE_DEFAULT)
            channel.description = "Shown only when a payment SMS arrives"
            manager.createNotificationChannel(channel)
        }
        val amount = extractAmount(body)
        val title = if (amount.isNotEmpty()) "Payment received • $amount" else "Payment SMS received"
        val lines = mutableListOf<String>()
        if (sender.isNotBlank()) lines.add("From: $sender")
        if (trx.isNotBlank()) lines.add("TrxID: $trx")
        lines.add(if (synced) "Synced to NS-PAY ✓" else "Saved • will sync automatically")
        val text = lines.joinToString("\n")

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
        val contentIntent = PendingIntent.getActivity(
            context, (id % 100000).toInt() + 1000, openIntent, flags
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_email)
            .setContentTitle(title)
            .setContentText(lines.firstOrNull().orEmpty())
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()
        // Unique id per record so each payment SMS gets its own notification.
        manager.notify((id % 100000).toInt() + 1000, notification)
    }

    private fun extractAmount(body: String): String {
        val patterns = listOf(
            Regex("(?i)(?:tk\\.?|bdt|৳)\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"),
            Regex("(?i)amount(?:\\s+of)?\\s*[:=]?\\s*(?:tk\\.?|bdt|৳)?\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)")
        )
        for (pattern in patterns) {
            val value = pattern.find(body)?.groupValues?.getOrNull(1)
            if (!value.isNullOrBlank()) return "৳$value"
        }
        return ""
    }
}

class PaymentSmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        if (!PaymentSync.isMonitoring(context)) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (parts.isNullOrEmpty()) return
        val body = parts.joinToString("") { it.messageBody.orEmpty() }.trim()
        val sender = parts.firstOrNull()?.originatingAddress.orEmpty()
        if (!isPayment(body)) return
        val trx = Regex("(?i)(?:trx\\s*id|txn\\s*id|trxid|txnid)\\s*[:= -]?\\s*([A-Z0-9-]+)")
            .find(body)?.groupValues?.getOrNull(1).orEmpty()
        val id = PaymentSms(context).save(sender, body, trx)
        PaymentSync.scheduleRetry(context)
        // Sync right away in the background, then alert the user once.
        val pendingResult = goAsync()
        val appContext = context.applicationContext
        Thread {
            try {
                PaymentSync.syncPending(appContext)
                val synced = PaymentSms(appContext).isSynced(id)
                PaymentSync.notifyPayment(appContext, id, sender, body, trx, synced)
            } catch (e: Exception) {
                Log.w(TAG, "Immediate sync failed: ${e.message}")
                PaymentSync.notifyPayment(appContext, id, sender, body, trx, false)
            } finally {
                pendingResult.finish()
            }
        }.start()
    }

    private fun isPayment(body: String): Boolean {
        val text = body.lowercase(Locale.ROOT)
        val hasId = listOf("trxid", "txnid", "trx id", "txn id").any { text.contains(it) }
        val hasPayment = listOf("received", "payment", "cash in", "credited", "amount").any { text.contains(it) }
        return hasId && hasPayment
    }
}

/** Fired by the 15-minute inexact alarm to retry the pending queue. */
class PaymentRetryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (!PaymentSync.isMonitoring(context)) return
        val pendingResult = goAsync()
        val appContext = context.applicationContext
        Thread {
            try {
                PaymentSync.syncPending(appContext)
            } finally {
                pendingResult.finish()
            }
        }.start()
    }
}

class PaymentBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_BOOT_COMPLETED) return
        if (!PaymentSync.isMonitoring(context)) return
        // Re-arm the retry alarm and flush anything queued before shutdown.
        PaymentSync.scheduleRetry(context)
        val pendingResult = goAsync()
        val appContext = context.applicationContext
        Thread {
            try {
                PaymentSync.syncPending(appContext)
            } finally {
                pendingResult.finish()
            }
        }.start()
    }
}
