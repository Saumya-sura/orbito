package com.example.orbito

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val focusAlarmChannel = "com.example.orbito/focus_alarm"
    private val alarmNotificationId = 9042
    private val alarmChannelId = "orbito_focus_alarm_channel"

    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, focusAlarmChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startAlarm" -> {
                        val title = call.argument<String>("title") ?: "Orbito Focus Complete"
                        val body = call.argument<String>("body") ?: "Tap to turn off your focus completion rhyme."
                        startPersistentAlarm(title, body)
                        result.success(true)
                    }
                    "stopAlarm" -> {
                        stopPersistentAlarm()
                        result.success(true)
                    }
                    "scheduleReminder" -> {
                        val id = call.argument<Int>("id") ?: 9101
                        val triggerAt = call.argument<Number>("triggerAtEpochMs")?.toLong() ?: 0L
                        val title = call.argument<String>("title") ?: "Orbito Reminder"
                        val body = call.argument<String>("body") ?: ""
                        val routeUri = call.argument<String>("routeUri") ?: "orbito://focus"
                        val repeatingDaily = call.argument<Boolean>("repeatingDaily") ?: false
                        scheduleOsReminder(id, triggerAt, title, body, routeUri, repeatingDaily)
                        result.success(true)
                    }
                    "cancelReminder" -> {
                        val id = call.argument<Int>("id") ?: 9101
                        cancelOsReminder(id)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startPersistentAlarm(title: String, body: String) {
        stopPersistentAlarm()

        // 1. Loop device alarm/ringtone stream cleanly
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

            if (uri != null) {
                mediaPlayer = MediaPlayer().apply {
                    setDataSource(applicationContext, uri)
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    isLooping = true
                    prepare()
                    start()
                }
            }
        } catch (_: Exception) {
            // Safely continue with TTS rhyme + persistent notification
        }

        // 2. Repeating gentle pulse vibration
        try {
            val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                manager.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            vibrator = vib
            val pattern = longArrayOf(0, 450, 350, 450, 1000)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vib.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vib.vibrate(pattern, 0)
            }
        } catch (_: Exception) {
        }

        // 3. Persistent non-dismissible system notification
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    alarmChannelId,
                    "Focus Completion Alarm",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Persistent focus completion rhyme alarm until tapped off"
                    enableVibration(true)
                }
                nm.createNotificationChannel(channel)
            }

            val launchIntent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                this,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val notification = NotificationCompat.Builder(this, alarmChannelId)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_MAX)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setOngoing(true)
                .setAutoCancel(false)
                .setContentIntent(pendingIntent)
                .build()

            nm.notify(alarmNotificationId, notification)
        } catch (_: Exception) {
        }
    }

    private fun stopPersistentAlarm() {
        try {
            mediaPlayer?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
            mediaPlayer = null
        } catch (_: Exception) {
        }

        try {
            vibrator?.cancel()
            vibrator = null
        } catch (_: Exception) {
        }

        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(alarmNotificationId)
        } catch (_: Exception) {
        }
    }

    private fun scheduleOsReminder(
        id: Int,
        triggerAtMs: Long,
        title: String,
        body: String,
        routeUri: String,
        repeatingDaily: Boolean
    ) {
        if (triggerAtMs <= 0L) return
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(applicationContext, OrbitoReminderReceiver::class.java).apply {
                putExtra("notificationId", id)
                putExtra("title", title)
                putExtra("body", body)
                putExtra("routeUri", routeUri)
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

    override fun onDestroy() {
        stopPersistentAlarm()
        super.onDestroy()
    }
}
