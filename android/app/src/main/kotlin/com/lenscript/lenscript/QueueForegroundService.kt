package com.lenscript.lenscript

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder

/// 前台服务：在通知栏显示生成队列进度，并在应用退到后台时维持进程运行。
class QueueForegroundService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createChannel()
    }

    override fun onDestroy() {
        isRunning = false
        super.onDestroy()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val total = intent?.getIntExtra("total", 1) ?: 1
        val done = intent?.getIntExtra("done", 0) ?: 0
        val title = intent?.getStringExtra("title") ?: "Lenscript 正在生成"
        val body = intent?.getStringExtra("body") ?: "处理中…"
        startForeground(NOTIF_ID, buildNotification(total, done, title, body))
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // 用户从最近任务划掉应用时结束服务，避免留下僵尸通知。
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    private fun buildNotification(total: Int, done: Int, title: String, body: String): Notification {
        val builder: Notification.Builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val safeTotal = if (total < 1) 1 else total
        val safeDone = done.coerceIn(0, safeTotal)
        return builder
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(contentIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setProgress(safeTotal, safeDone, false)
            .build()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "生成队列",
                NotificationManager.IMPORTANCE_LOW,
            )
            channel.description = "显示图片生成队列进度"
            channel.setShowBadge(false)
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    companion object {
        const val CHANNEL_ID = "lenscript_generation_queue"
        const val NOTIF_ID = 4201

        @Volatile
        var isRunning: Boolean = false
    }
}
