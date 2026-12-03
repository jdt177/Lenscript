package com.lenscript.lenscript

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.lenscript/queue_service"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        val total = (call.argument<Any>("total") as? Number)?.toInt() ?: 1
                        val done = (call.argument<Any>("done") as? Number)?.toInt() ?: 0
                        val title = call.argument<String>("title") ?: "Lenscript 正在生成"
                        val body = call.argument<String>("body") ?: "处理中…"
                        val intent = Intent(this, QueueForegroundService::class.java).apply {
                            putExtra("total", total)
                            putExtra("done", done)
                            putExtra("title", title)
                            putExtra("body", body)
                        }
                        try {
                            if (QueueForegroundService.isRunning) {
                                // 服务已在运行：从后台更新进度用 startService 即可。
                                startService(intent)
                            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                        } catch (e: Exception) {
                            try {
                                startService(intent)
                            } catch (_: Exception) {
                            }
                        }
                        result.success(true)
                    }
                    "stop" -> {
                        stopService(Intent(this, QueueForegroundService::class.java))
                        result.success(true)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                            PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQUEST_NOTIFICATION_PERMISSION,
                            )
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    companion object {
        private const val REQUEST_NOTIFICATION_PERMISSION = 4202
    }
}
