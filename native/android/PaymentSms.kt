package com.nstopup.ns_pay

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.os.Build
import android.os.IBinder
import android.provider.Telephony
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat
import java.net.HttpURLConnection
import java.net.URLEncoder
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

private const val TAG = "NS_PAY_SMS"
private const val CHANNEL_ID = "ns_pay_sms_monitor"
private const val API_BASE = "https://getway.nstopup.com"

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

class PaymentSmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val prefs = context.getSharedPreferences(PaymentSms.PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("monitoring_enabled", false)) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (parts.isNullOrEmpty()) return
        val body = parts.joinToString("") { it.messageBody.orEmpty() }.trim()
        val sender = parts.firstOrNull()?.originatingAddress.orEmpty()
        if (!isPayment(body)) return
        val trx = Regex("(?i)(?:trx\\s*id|txn\\s*id|trxid|txnid)\\s*[:= -]?\\s*([A-Z0-9-]+)")
            .find(body)?.groupValues?.getOrNull(1).orEmpty()
        PaymentSms(context).save(sender, body, trx)
        val service = Intent(context, PaymentSyncService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(service)
        else context.startService(service)
    }

    private fun isPayment(body: String): Boolean {
        val text = body.lowercase(Locale.ROOT)
        val hasId = listOf("trxid", "txnid", "trx id", "txn id").any { text.contains(it) }
        val hasPayment = listOf("received", "payment", "cash in", "credited", "amount").any { text.contains(it) }
        return hasId && hasPayment
    }
}

class PaymentSyncService : Service() {
    private val executor = Executors.newSingleThreadExecutor()
    @Volatile private var running = false

    override fun onCreate() {
        super.onCreate()
        createChannel()
        startForeground(7413, buildNotification("Waiting for payment messages"))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val enabled = getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE).getBoolean("monitoring_enabled", false)
        if (!enabled) { stopSelf(); return START_NOT_STICKY }
        if (!running) {
            running = true
            executor.execute {
                try {
                    while (getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE).getBoolean("monitoring_enabled", false)) {
                        val db = PaymentSms(this)
                        val queue = db.pending()
                        for (item in queue) {
                            try {
                                if (upload(item)) db.markSynced(item["id"]!!)
                            } catch (e: Exception) { Log.w(TAG, "Sync deferred: ${e.message}") }
                        }
                        val pendingCount = db.pending().size
                        db.close()
                        val manager = getSystemService(NotificationManager::class.java)
                        manager.notify(7413, buildNotification(if (pendingCount == 0) "Monitoring payment SMS • All synced" else "$pendingCount payment message(s) waiting to sync"))
                        Thread.sleep(30000)
                    }
                } catch (e: InterruptedException) {
                    Thread.currentThread().interrupt()
                } finally {
                    running = false
                    stopSelf()
                }
            }
        }
        return START_STICKY
    }

    private fun upload(item: Map<String, String>): Boolean {
        val prefs = getSharedPreferences(PaymentSms.PREFS, MODE_PRIVATE)
        val email = prefs.getString("user_email", "").orEmpty()
        val key = prefs.getString("device_key", "").orEmpty()
        if (email.isBlank() || key.isBlank()) return false
        val data = listOf(
            "user_email" to email, "device_key" to key,
            "device_ip" to Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID).orEmpty(), "address" to item["sender"].orEmpty(),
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

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            val channel = NotificationChannel(CHANNEL_ID, "Payment SMS monitoring", NotificationManager.IMPORTANCE_LOW)
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun buildNotification(message: String): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("NS-PAY is active")
            .setContentText(message)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()

    override fun onDestroy() {
        running = false
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}

class PaymentBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_BOOT_COMPLETED) return
        val enabled = context.getSharedPreferences(PaymentSms.PREFS, Context.MODE_PRIVATE)
            .getBoolean("monitoring_enabled", false)
        if (enabled) {
            val service = Intent(context, PaymentSyncService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(service)
            else context.startService(service)
        }
    }
}
