package com.example.bed_care

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant

private const val tag = "CareWatch"
private const val prefsName = "care_watch"
private const val enabledKey = "enabled"
private const val channelId = "care-watch"
private const val notificationId = 41
private const val alarmRequest = 41
private const val methodChannel = "bed_care/watch"

object CareWatch {
    private val watcher = ComponentName(
        "com.example.bed_care_watch",
        "com.example.bed_care_watch.WatchService",
    )

    fun start(context: Context, token: String?) {
        val app = context.applicationContext
        if (!token.isNullOrBlank() && startWatcher(app, token)) {
            setEnabled(app, false)
            cancel(app)
            app.stopService(Intent(app, CareWatchService::class.java))
            return
        }
        setEnabled(app, true)
        ensureService(app)
        schedule(app)
    }

    fun stop(context: Context) {
        val app = context.applicationContext
        stopWatcher(app)
        setEnabled(app, false)
        cancel(app)
        app.stopService(Intent(app, CareWatchService::class.java))
    }

    private fun startWatcher(context: Context, token: String): Boolean {
        val intent = Intent().setComponent(watcher).putExtra("token", token)
        val ask = Intent().setComponent(
            ComponentName(
                "com.example.bed_care_watch",
                "com.example.bed_care_watch.WatchPermission",
            ),
        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
            try {
                context.startActivity(ask)
            } catch (_: Exception) {
            }
            true
        } catch (error: Exception) {
            Log.w(tag, "separate watcher unavailable", error)
            false
        }
    }

    private fun stopWatcher(context: Context) {
        val intent = Intent().setComponent(watcher).setAction("stop")
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        } catch (_: Exception) {
        }
    }

    fun enabled(context: Context): Boolean {
        return context.applicationContext
            .getSharedPreferences(prefsName, Context.MODE_PRIVATE)
            .getBoolean(enabledKey, false)
    }

    fun schedule(context: Context) {
        val app = context.applicationContext
        val alarm = app.getSystemService(AlarmManager::class.java) ?: return
        val pending = pending(app)
        val whenMs = System.currentTimeMillis() + 15_000L
        try {
            alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pending)
        } catch (_: SecurityException) {
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pending)
        }
    }

    fun ensureService(context: Context) {
        val app = context.applicationContext
        val intent = Intent(app, CareWatchService::class.java)
        var lastError: Exception? = null
        repeat(6) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    app.startForegroundService(intent)
                } else {
                    app.startService(intent)
                }
                return
            } catch (error: Exception) {
                lastError = error
                Thread.sleep(1000)
            }
        }
        Log.w(tag, "service start failed", lastError)
    }

    private fun setEnabled(context: Context, enabled: Boolean) {
        context.getSharedPreferences(prefsName, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(enabledKey, enabled)
            .commit()
    }

    private fun cancel(context: Context) {
        val alarm = context.getSystemService(AlarmManager::class.java) ?: return
        alarm.cancel(pending(context))
    }

    private fun pending(context: Context): PendingIntent {
        val intent = Intent(context, CareWatchReceiver::class.java)
        return PendingIntent.getBroadcast(
            context,
            alarmRequest,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

class CareWatchReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!CareWatch.enabled(context)) return
        val pending = goAsync()
        Thread {
            try {
                CareWatch.schedule(context)
                CareWatch.ensureService(context)
            } finally {
                pending.finish()
            }
        }.start()
    }
}

class CareWatchService : Service() {
    private var engine: FlutterEngine? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        promote()
        if (!CareWatch.enabled(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        startEngine()
        return START_STICKY
    }

    override fun onDestroy() {
        engine?.destroy()
        engine = null
        super.onDestroy()
    }

    private fun promote() {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "การเฝ้าดู",
                NotificationManager.IMPORTANCE_LOW,
            )
            channel.setShowBadge(false)
            channel.setSound(null, null)
            channel.enableVibration(false)
            manager?.createNotificationChannel(channel)
        }
        val notification = Notification.Builder(this, channelId)
            .setContentTitle("เตียงดูแล")
            .setContentText("กำลังเฝ้าดู ปิดหน้าแอปได้")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                notificationId,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(notificationId, notification)
        }
    }

    private fun startEngine() {
        if (engine != null) return
        val loader = FlutterInjector.instance().flutterLoader()
        if (!loader.initialized()) {
            loader.startInitialization(applicationContext)
            loader.ensureInitializationComplete(applicationContext, null)
        }
        val created = FlutterEngine(this)
        GeneratedPluginRegistrant.registerWith(created)
        MethodChannel(created.dartExecutor.binaryMessenger, methodChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "enabled") {
                    result.success(CareWatch.enabled(this))
                } else {
                    result.notImplemented()
                }
            }
        created.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(
                loader.findAppBundlePath(),
                "careWatchLoop",
            ),
        )
        engine = created
        Log.i(tag, "watch engine started")
    }
}
