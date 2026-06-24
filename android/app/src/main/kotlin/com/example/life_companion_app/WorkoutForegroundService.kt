package com.example.life_companion_app

import android.app.*
import android.content.Context
import android.content.Intent
import android.os.IBinder
import androidx.core.app.NotificationCompat

class WorkoutForegroundService : Service() {

    companion object {
        const val CHANNEL_ID      = "workout_tracking_channel"
        const val NOTIFICATION_ID = 9001
        const val ACTION_START    = "ACTION_START"
        const val ACTION_UPDATE   = "ACTION_UPDATE"
        const val ACTION_STOP     = "ACTION_STOP"
        const val EXTRA_TYPE      = "type"
        const val EXTRA_TIME      = "time"
        const val EXTRA_DIST      = "dist"
        const val EXTRA_PACE      = "pace"
        const val EXTRA_PAUSED    = "paused"
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START, ACTION_UPDATE -> {
                val type   = intent.getStringExtra(EXTRA_TYPE)   ?: "运动"
                val time   = intent.getStringExtra(EXTRA_TIME)   ?: "00:00"
                val dist   = intent.getStringExtra(EXTRA_DIST)   ?: "0.00"
                val pace   = intent.getStringExtra(EXTRA_PACE)   ?: "--'--\""
                val paused = intent.getBooleanExtra(EXTRA_PAUSED, false)
                startForeground(NOTIFICATION_ID, buildNotification(type, time, dist, pace, paused))
            }
            ACTION_STOP -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
            }
        }
        return START_STICKY
    }

    private fun buildNotification(
        type: String, time: String, dist: String, pace: String, paused: Boolean
    ): Notification {
        // 点击通知跳回 App
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?.apply { flags = Intent.FLAG_ACTIVITY_SINGLE_TOP }
        val pendingIntent = PendingIntent.getActivity(
            this, 0, launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val statusLabel = if (paused) "已暂停" else "进行中"
        val title = "$type · $time · ${dist}km"
        val content = "配速 $pace · $statusLabel"

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(content)
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(pendingIntent)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private fun createNotificationChannel() {
        val channel = NotificationChannel(
            CHANNEL_ID,
            "实时运动追踪",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "显示跑步/骑行等实时数据"
            setShowBadge(false)
        }
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .createNotificationChannel(channel)
    }
}
