package com.esjzone.reader

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.esjzone.reader/native"
        private const val NOTIF_CHANNEL_ID = "esjzone_download_channel"
        private const val NOTIF_CHANNEL_NAME = "小說下載進度"
        private const val DEFAULT_NOTIF_ID = 7210
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createNotificationChannel()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStorageDir" -> {
                        val externalDir = applicationContext.getExternalFilesDir(null)
                        val targetDir = externalDir ?: applicationContext.filesDir
                        if (externalDir != null) {
                            migrateLegacyDownloads(
                                File(applicationContext.filesDir, "novel_downloads"),
                                File(externalDir, "novel_downloads")
                            )
                        }
                        result.success(targetDir.absolutePath)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                                PackageManager.PERMISSION_GRANTED
                            ) {
                                requestPermissions(
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    DEFAULT_NOTIF_ID
                                )
                            }
                        }
                        result.success(true)
                    }
                    "showDownloadNotification" -> {
                        val title = call.argument<String>("title") ?: "ESJZone 小說下載"
                        val body = call.argument<String>("body") ?: ""
                        val progress = call.argument<Int>("progress") ?: 0
                        val maxProgress = call.argument<Int>("maxProgress") ?: 100
                        val ongoing = call.argument<Boolean>("ongoing") ?: false
                        val indeterminate = call.argument<Boolean>("indeterminate") ?: false
                        val id = call.argument<Int>("id") ?: DEFAULT_NOTIF_ID

                        showNotification(
                            id = id,
                            title = title,
                            body = body,
                            progress = progress,
                            maxProgress = maxProgress,
                            ongoing = ongoing,
                            indeterminate = indeterminate
                        )
                        result.success(true)
                    }
                    "cancelDownloadNotification" -> {
                        val id = call.argument<Int>("id") ?: DEFAULT_NOTIF_ID
                        val manager =
                            getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        manager.cancel(id)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                NOTIF_CHANNEL_ID,
                NOTIF_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "顯示 ESJZone 小說離線快取與下載進度"
                setShowBadge(false)
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }

    private fun showNotification(
        id: Int,
        title: String,
        body: String,
        progress: Int,
        maxProgress: Int,
        ongoing: Boolean,
        indeterminate: Boolean
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                return
            }
        }

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(this, 0, launchIntent, pendingFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(this, NOTIF_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(this)
        }

        builder.setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(applicationInfo.icon)
            .setContentIntent(pendingIntent)
            .setOngoing(ongoing)
            .setOnlyAlertOnce(true)
            .setAutoCancel(!ongoing)

        if (maxProgress > 0) {
            builder.setProgress(maxProgress, progress.coerceIn(0, maxProgress), indeterminate)
        } else {
            builder.setProgress(0, 0, false)
        }

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(id, builder.build())
    }

    private fun migrateLegacyDownloads(legacyDir: File, targetDir: File) {
        try {
            if (!legacyDir.exists() || !legacyDir.isDirectory) return
            val children = legacyDir.listFiles() ?: return
            if (children.isEmpty()) return
            if (!targetDir.exists()) {
                targetDir.mkdirs()
            }
            for (child in children) {
                val dest = File(targetDir, child.name)
                if (!dest.exists()) {
                    child.copyRecursively(dest, overwrite = false)
                }
                child.deleteRecursively()
            }
            if (legacyDir.listFiles()?.isEmpty() == true) {
                legacyDir.delete()
            }
        } catch (_: Exception) {
        }
    }
}
