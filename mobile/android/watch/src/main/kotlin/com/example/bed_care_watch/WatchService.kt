package com.example.bed_care_watch

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

private const val apiUrl = "https://ctlfrnuzqczbjlzuaohf.supabase.co/rest/v1/rpc/open_care_alerts"
private const val apiKey = "sb_publishable_Mq0fTLwkQfD3ikWMz_kD9Q_eKJYgz_o"
private const val prefsName = "watch"
private const val tokenKey = "token"
private const val postedKey = "posted"
private const val watchChannel = "care-watch"
private const val alertChannel = "care-alerts-public"
private const val watchNotificationId = 41

class WatchPermission : Activity() {
    override fun onStart() {
        super.onStart()
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        } else {
            finish()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        finish()
    }
}

class WatchBoot : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (token(context) == null) return
        val service = Intent(context, WatchService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(service)
        } else {
            context.startService(service)
        }
    }
}

class WatchService : Service() {
    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var looping = false
    private val tick = object : Runnable {
        override fun run() {
            poll()
            handler?.postDelayed(this, 15_000)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        promote()
        if (intent?.action == "stop") {
            clearToken()
            cancelPosted()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }
        val incoming = intent?.getStringExtra("token")
        if (!incoming.isNullOrBlank()) saveToken(incoming)
        if (token(this) == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        startLoop()
        return START_STICKY
    }

    override fun onDestroy() {
        handler?.removeCallbacksAndMessages(null)
        thread?.quitSafely()
        thread = null
        handler = null
        looping = false
        super.onDestroy()
    }

    private fun startLoop() {
        if (looping) return
        looping = true
        val worker = HandlerThread("care-watch")
        worker.start()
        thread = worker
        handler = Handler(worker.looper)
        handler?.post(tick)
    }

    private fun poll() {
        val current = token(this) ?: return
        val alerts = try {
            loadAlerts(current)
        } catch (_: Exception) {
            return
        }
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val seen = posted().toMutableSet()
        val open = mutableSetOf<String>()
        for (index in 0 until alerts.length()) {
            val row = alerts.optJSONObject(index) ?: continue
            val id = row.optString("id")
            if (id.isBlank()) continue
            open.add(id)
            if (seen.contains(id)) continue
            manager.notify(alertId(id), alertNotification(row))
            seen.add(id)
        }
        for (id in seen) {
            if (open.contains(id)) continue
            manager.cancel(alertId(id))
        }
        savePosted(open)
    }

    private fun loadAlerts(current: String): JSONArray {
        val connection = URL(apiUrl).openConnection() as HttpURLConnection
        connection.requestMethod = "POST"
        connection.connectTimeout = 10_000
        connection.readTimeout = 10_000
        connection.doOutput = true
        connection.setRequestProperty("apikey", apiKey)
        connection.setRequestProperty("Authorization", "Bearer $apiKey")
        connection.setRequestProperty("Content-Type", "application/json")
        connection.setRequestProperty("Accept", "application/json")
        connection.outputStream.use { stream ->
            stream.write(JSONObject().put("p_token", current).toString().toByteArray())
        }
        return try {
            val code = connection.responseCode
            val text = if (code in 200..299) {
                connection.inputStream.bufferedReader().readText()
            } else {
                ""
            }
            val trimmed = text.trim()
            if (trimmed.startsWith("[")) JSONArray(trimmed) else JSONArray()
        } finally {
            connection.disconnect()
        }
    }

    private fun alertNotification(row: JSONObject): Notification {
        val launch = packageManager.getLaunchIntentForPackage("com.example.bed_care")
        val tap = launch?.let {
            PendingIntent.getActivity(
                this,
                0,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        return Notification.Builder(this, alertChannel)
            .setContentTitle(row.optString("title"))
            .setContentText(row.optString("body"))
            .setSmallIcon(R.drawable.ic_alert)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_EVENT)
            .setAutoCancel(true)
            .setContentIntent(tap)
            .build()
    }

    private fun promote() {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val quiet = NotificationChannel(
                watchChannel,
                "การเฝ้าดู",
                NotificationManager.IMPORTANCE_LOW,
            )
            quiet.setShowBadge(false)
            quiet.setSound(null, null)
            quiet.enableVibration(false)
            manager?.createNotificationChannel(quiet)
            val alerts = NotificationChannel(
                alertChannel,
                "เหตุจากอีกเครื่อง",
                NotificationManager.IMPORTANCE_MAX,
            )
            alerts.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            manager?.createNotificationChannel(alerts)
        }
        val notification = Notification.Builder(this, watchChannel)
            .setContentTitle("เตียงดูแล")
            .setContentText("กำลังเฝ้าดู ปิดแอปได้")
            .setSmallIcon(R.drawable.ic_alert)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                watchNotificationId,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(watchNotificationId, notification)
        }
    }

    private fun posted(): Set<String> {
        return getSharedPreferences(prefsName, MODE_PRIVATE).getStringSet(postedKey, emptySet())
            ?: emptySet()
    }

    private fun savePosted(ids: Set<String>) {
        getSharedPreferences(prefsName, MODE_PRIVATE).edit().putStringSet(postedKey, ids).apply()
    }

    private fun cancelPosted() {
        val manager = getSystemService(NotificationManager::class.java)
        for (id in posted()) {
            manager?.cancel(alertId(id))
        }
        savePosted(emptySet())
    }

    private fun saveToken(value: String) {
        getSharedPreferences(prefsName, MODE_PRIVATE).edit().putString(tokenKey, value).commit()
    }

    private fun clearToken() {
        getSharedPreferences(prefsName, MODE_PRIVATE).edit().remove(tokenKey).commit()
    }
}

private fun token(context: Context): String? {
    return context.getSharedPreferences(prefsName, Context.MODE_PRIVATE)
        .getString(tokenKey, null)
        ?.takeIf { it.length >= 32 }
}

private fun alertId(id: String): Int {
    var hash = 0
    for (unit in id) {
        hash = (hash * 31 + unit.code) and 0x3fffffff
    }
    return 20000 + (hash % 20000)
}
