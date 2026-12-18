package com.example.orbito

import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val focusAlarmChannelName = "com.example.orbito/focus_alarm"
    private val widgetLinksChannelName = "com.example.orbito/widget_links"
    private val fileVaultChannelName = "com.example.orbito/file_vault"
    private val pickDocumentReqCode = 9412

    private var focusAlarmChannel: MethodChannel? = null
    private var widgetLinksChannel: MethodChannel? = null
    private var pendingWidgetUri: String? = null
    private var pendingPickResult: MethodChannel.Result? = null

    private fun extractWidgetUri(intent: Intent?): String? {
        val dataStr = intent?.dataString ?: return null
        return if (dataStr.startsWith("orbito://", ignoreCase = true) ||
            intent.action == "es.antonborri.home_widget.action.LAUNCH"
        ) {
            dataStr
        } else {
            null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        pendingWidgetUri = extractWidgetUri(intent)

        widgetLinksChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            widgetLinksChannelName
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumeInitialWidgetUri" -> {
                        val uri = pendingWidgetUri
                        pendingWidgetUri = null
                        result.success(uri)
                    }
                    "requestPinWidgetSafe" -> {
                        val providerName = call.argument<String>("providerName")
                        if (providerName.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            result.success(requestPinWidgetSafe(providerName))
                        }
                    }
                    "requestPinShortcutSafe" -> {
                        val sId = call.argument<String>("shortcutId") ?: ""
                        val label = call.argument<String>("label") ?: ""
                        val routeUri = call.argument<String>("routeUri") ?: "orbito://action/open"
                        if (sId.isBlank() || label.isBlank()) {
                            result.success(false)
                        } else {
                            result.success(requestPinShortcutSafe(sId, label, routeUri))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            fileVaultChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickDocument" -> {
                    if (pendingPickResult != null) {
                        result.error("BUSY", "Document picker already active", null)
                        return@setMethodCallHandler
                    }
                    pendingPickResult = result
                    try {
                        val pickerIntent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }
                        startActivityForResult(pickerIntent, pickDocumentReqCode)
                    } catch (e: Throwable) {
                        pendingPickResult = null
                        result.error("PICK_FAILED", e.message, null)
                    }
                }
                "openOrSaveDocument" -> {
                    val fileName = call.argument<String>("fileName") ?: "document"
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                    val bytes = call.argument<ByteArray>("bytes")
                    val forceDownload = call.argument<Boolean>("forceDownload") ?: false
                    if (bytes == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(openOrSaveVaultDocument(fileName, mimeType, bytes, forceDownload))
                }
                "consumeSharedCacheFile" -> {
                    val path = call.argument<String>("path") ?: ""
                    result.success(consumeSharedInboxBytes(path))
                }
                else -> result.notImplemented()
            }
        }

        val alarmCh = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, focusAlarmChannelName)
        focusAlarmChannel = alarmCh
        OrbitoAlarmPlayer.onAlarmStoppedExternally = {
            runOnUiThread {
                focusAlarmChannel?.invokeMethod("onExternalStopAlarm", null)
            }
        }
        OrbitoAlarmPlayer.onFocusControlAction = { actionKey ->
            runOnUiThread {
                focusAlarmChannel?.invokeMethod("onExternalFocusControl", actionKey)
            }
        }
        dismissNotificationIfRequested(intent)

        alarmCh.setMethodCallHandler { call, result ->
            when (call.method) {
                "startAlarm" -> {
                    val title = call.argument<String>("title") ?: "Orbito Focus Complete"
                    val body = call.argument<String>("body") ?: "Tap to turn off your focus completion rhyme."
                    OrbitoAlarmPlayer.startAlarm(this, title, body)
                    result.success(true)
                }
                "stopAlarm" -> {
                    OrbitoAlarmPlayer.stopAlarm(this, notifyFlutter = false)
                    result.success(true)
                }
                "updateRunningFocusNotification" -> {
                    val title = call.argument<String>("title") ?: "Orbito Focus"
                    val isRunning = call.argument<Boolean>("isRunning") ?: true
                    val isCountdown = call.argument<Boolean>("isCountdown") ?: true
                    val targetEpochMs = call.argument<Number>("targetEpochMs")?.toLong() ?: 0L
                    val remainingSecs = call.argument<Int>("remainingSecs") ?: 0
                    val phaseStartEpochMs = call.argument<Number>("phaseStartEpochMs")?.toLong() ?: 0L
                    val modeLabel = call.argument<String>("modeLabel") ?: "Focus"
                    OrbitoAlarmPlayer.updateRunningFocusNotification(
                        this,
                        title,
                        isRunning,
                        isCountdown,
                        targetEpochMs,
                        remainingSecs,
                        phaseStartEpochMs,
                        modeLabel
                    )
                    result.success(true)
                }
                "cancelRunningFocusNotification" -> {
                    OrbitoAlarmPlayer.cancelRunningFocusNotification(this)
                    result.success(true)
                }
                "startAmbientSound" -> {
                    val kind = call.argument<String>("kind") ?: "off"
                    val volume = (call.argument<Number>("volume")?.toFloat() ?: 0.45f)
                    OrbitoAmbientAudio.start(kind, volume)
                    result.success(true)
                }
                "stopAmbientSound" -> {
                    OrbitoAmbientAudio.stop()
                    result.success(true)
                }
                "setAmbientVolume" -> {
                    val volume = (call.argument<Number>("volume")?.toFloat() ?: 0.45f)
                    OrbitoAmbientAudio.setVolume(volume)
                    result.success(true)
                }
                "scheduleReminder" -> {
                    val id = call.argument<Int>("id") ?: 9101
                    val triggerAt = call.argument<Number>("triggerAtEpochMs")?.toLong() ?: 0L
                    val title = call.argument<String>("title") ?: "Orbito Reminder"
                    val body = call.argument<String>("body") ?: ""
                    val routeUri = call.argument<String>("routeUri") ?: "orbito://focus"
                    val repeatingDaily = call.argument<Boolean>("repeatingDaily") ?: false
                    val actionType = call.argument<String>("actionType") ?: "notification"
                    val itemId = call.argument<String>("itemId") ?: ""
                    val itemKind = call.argument<String>("itemKind") ?: ""
                    val focusMinutes = call.argument<Int>("focusMinutes") ?: 25
                    scheduleOsReminder(
                        id,
                        triggerAt,
                        title,
                        body,
                        routeUri,
                        repeatingDaily,
                        actionType,
                        itemId,
                        itemKind,
                        focusMinutes
                    )
                    result.success(true)
                }
                "triggerTestInteractiveReminder" -> {
                    val title = call.argument<String>("title") ?: "Orbito Task Reminder"
                    val body = call.argument<String>("body") ?: "Interactive actions ready: Mark Done, Snooze 30m, or 25m Focus."
                    val testIntent = Intent(applicationContext, OrbitoReminderReceiver::class.java).apply {
                        putExtra("notificationId", 9155)
                        putExtra("title", title)
                        putExtra("body", body)
                        putExtra("routeUri", "orbito://planner")
                        putExtra("actionType", "task_reminder")
                        putExtra("itemId", "demo_sample")
                        putExtra("itemKind", "task")
                        putExtra("focusMinutes", 25)
                    }
                    sendBroadcast(testIntent)
                    result.success(true)
                }
                "cancelReminder" -> {
                    val id = call.argument<Int>("id") ?: 9101
                    cancelOsReminder(id)
                    result.success(true)
                }
                "getBackgroundHealthStatus" -> {
                    result.success(getBackgroundHealthStatus())
                }
                "requestExactAlarmPermission" -> {
                    requestExactAlarmPermission()
                    result.success(true)
                }
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
                    result.success(true)
                }
                "openAppNotificationSettings" -> {
                    openAppNotificationSettings()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getBackgroundHealthStatus(): Map<String, Boolean> {
        val exactAlarmAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                (getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
            } catch (_: Exception) {
                true
            }
        } else {
            true
        }
        val batteryUnrestricted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                (getSystemService(Context.POWER_SERVICE) as PowerManager)
                    .isIgnoringBatteryOptimizations(packageName)
            } catch (_: Exception) {
                true
            }
        } else {
            true
        }
        val notificationsAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .areNotificationsEnabled()
            } catch (_: Exception) {
                true
            }
        } else {
            true
        }
        return mapOf(
            "exactAlarmAllowed" to exactAlarmAllowed,
            "batteryUnrestricted" to batteryUnrestricted,
            "notificationsAllowed" to notificationsAllowed
        )
    }

    private fun requestExactAlarmPermission() {
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                    data = Uri.parse("package:$packageName")
                }
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        } catch (_: Exception) {
        }
    }

    private fun requestIgnoreBatteryOptimizations() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
        } catch (_: Exception) {
            try {
                val fallback = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(fallback)
            } catch (_: Exception) {
            }
        }
    }

    private fun openAppNotificationSettings() {
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        } catch (_: Exception) {
        }
    }

    private fun scheduleOsReminder(
        id: Int,
        triggerAtMs: Long,
        title: String,
        body: String,
        routeUri: String,
        repeatingDaily: Boolean,
        actionType: String = "notification",
        itemId: String = "",
        itemKind: String = "",
        focusMinutes: Int = 25
    ) {
        if (triggerAtMs <= 0L) return
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(applicationContext, OrbitoReminderReceiver::class.java).apply {
                putExtra("notificationId", id)
                putExtra("title", title)
                putExtra("body", body)
                putExtra("routeUri", routeUri)
                putExtra("actionType", actionType)
                putExtra("itemId", itemId)
                putExtra("itemKind", itemKind)
                putExtra("focusMinutes", focusMinutes)
            }
            val pi = PendingIntent.getBroadcast(
                applicationContext,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            if (repeatingDaily) {
                am.setInexactRepeating(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMs,
                    AlarmManager.INTERVAL_DAY,
                    pi
                )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                try {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                } catch (_: SecurityException) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
            } else {
                am.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            }
        } catch (_: Exception) {
        }
    }

    private fun cancelOsReminder(id: Int) {
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(applicationContext, OrbitoReminderReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                applicationContext,
                id,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pi != null) {
                am.cancel(pi)
            }
        } catch (_: Exception) {
        }
    }

    private fun dismissNotificationIfRequested(intent: Intent?) {
        val cancelId = intent?.getIntExtra("cancelNotificationId", -1) ?: -1
        if (cancelId <= 0) return
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(cancelId)
        } catch (_: Exception) {
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        dismissNotificationIfRequested(intent)
        val uri = extractWidgetUri(intent) ?: return
        pendingWidgetUri = uri
        widgetLinksChannel?.invokeMethod("onWidgetUri", uri)
    }

    private fun requestPinWidgetSafe(providerName: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            val awm = AppWidgetManager.getInstance(applicationContext) ?: return false
            if (!awm.isRequestPinAppWidgetSupported) return false
            val clazz = Class.forName("$packageName.$providerName")
            val component = ComponentName(this, clazz)
            awm.requestPinAppWidget(component, null, null)
        } catch (t: Throwable) {
            Log.w("OrbitoWidgets", "requestPinWidgetSafe failed for $providerName", t)
            false
        }
    }

    private fun requestPinShortcutSafe(
        shortcutId: String,
        label: String,
        routeUri: String
    ): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            val sm = getSystemService(ShortcutManager::class.java) ?: return false
            if (!sm.isRequestPinShortcutSupported) return false
            val launchIntent = Intent(this, MainActivity::class.java).apply {
                action = "es.antonborri.home_widget.action.LAUNCH"
                data = Uri.parse(routeUri)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val shortcut = ShortcutInfo.Builder(this, shortcutId)
                .setShortLabel(label)
                .setLongLabel(label)
                .setIcon(Icon.createWithResource(this, R.mipmap.ic_launcher))
                .setIntent(launchIntent)
                .build()
            sm.requestPinShortcut(shortcut, null)
        } catch (t: Throwable) {
            Log.w("OrbitoShortcuts", "requestPinShortcutSafe failed for $shortcutId", t)
            false
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == pickDocumentReqCode) {
            val res = pendingPickResult
            pendingPickResult = null
            if (res == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                res.success(null)
                return
            }
            val uri = data.data!!
            try {
                var displayName = "document"
                contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                    val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIdx >= 0 && cursor.moveToFirst()) {
                        displayName = cursor.getString(nameIdx) ?: displayName
                    }
                }
                val mimeType = contentResolver.getType(uri) ?: "application/octet-stream"
                val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                if (bytes == null || bytes.size > 25 * 1024 * 1024) {
                    res.success(null)
                } else {
                    res.success(
                        mapOf(
                            "fileName" to displayName,
                            "mimeType" to mimeType,
                            "bytes" to bytes
                        )
                    )
                }
            } catch (t: Throwable) {
                Log.w("OrbitoVault", "Failed reading picked document", t)
                res.success(null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun openOrSaveVaultDocument(
        fileName: String,
        mimeType: String,
        bytes: ByteArray,
        forceDownload: Boolean
    ): Boolean {
        val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        if (forceDownload && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return try {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                    put(MediaStore.Downloads.MIME_TYPE, mimeType)
                    put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Orbito")
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: return false
                contentResolver.openOutputStream(uri)?.use { it.write(bytes) } ?: return false
                true
            } catch (t: Throwable) {
                Log.w("OrbitoVault", "MediaStore Downloads write failed", t)
                false
            }
        }

        return try {
            val cacheSubdir = File(cacheDir, "vault_cache").apply { mkdirs() }
            val outFile = File(cacheSubdir, safeName)
            outFile.writeBytes(bytes)
            val contentUri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                outFile
            )
            val viewIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, mimeType)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            try {
                startActivity(viewIntent)
            } catch (_: Throwable) {
                val shareIntent = Intent(Intent.ACTION_SEND).apply {
                    type = mimeType
                    putExtra(Intent.EXTRA_STREAM, contentUri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(Intent.createChooser(shareIntent, "Open or Save $fileName"))
            }
            true
        } catch (t: Throwable) {
            Log.w("OrbitoVault", "FileProvider open failed", t)
            false
        }
    }

    private fun consumeSharedInboxBytes(path: String): ByteArray? {
        if (path.isBlank()) return null
        return try {
            val inboxDir = File(cacheDir, "shared_inbox").canonicalFile
            val target = File(path).canonicalFile
            // Enforce strict containment inside shared_inbox to block path traversal
            if (!target.path.startsWith(inboxDir.path + File.separator)) return null
            if (!target.exists() || !target.isFile || target.length() > 25 * 1024 * 1024L) {
                target.delete()
                return null
            }
            val bytes = target.readBytes()
            target.delete()
            bytes
        } catch (t: Throwable) {
            Log.w("OrbitoVault", "consumeSharedInboxBytes failed", t)
            null
        }
    }

    override fun onDestroy() {
        OrbitoAlarmPlayer.onAlarmStoppedExternally = null
        OrbitoAlarmPlayer.onFocusControlAction = null
        OrbitoAlarmPlayer.stopAlarm(this, notifyFlutter = false)
        OrbitoAmbientAudio.stop()
        super.onDestroy()
    }
}
