package com.example.orbito

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat

/**
 * Process-wide singleton managing the persistent completion alarm (audio + vibration + notification)
 * and the silent ongoing Focus running notification (Pause / Resume / +5m).
 * Safe to invoke from either MainActivity OR OrbitoReminderReceiver when the app is backgrounded/killed.
 */
object OrbitoAlarmPlayer {
    const val ALARM_NOTIFICATION_ID = 9042
    const val RUNNING_FOCUS_NOTIFICATION_ID = 9043
    private const val ALARM_CHANNEL_ID = "orbito_focus_alarm_channel"
    private const val RUNNING_CHANNEL_ID = "orbito_focus_ongoing_channel"

    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    var onAlarmStoppedExternally: (() -> Unit)? = null

    fun startAlarm(context: Context, title: String, body: String) {
        stopAlarm(context, notifyFlutter = false)
        OrbitoAmbientAudio.stop()

        // 1. Looping alarm stream audio
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

            if (uri != null) {
                mediaPlayer = MediaPlayer().apply {
                    setDataSource(context.applicationContext, uri)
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
        }

        // 2. Looping pulse vibration
        try {
            val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                manager.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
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

        // 3. Persistent notification with inline STOP ALARM action + full-screen intent
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    ALARM_CHANNEL_ID,
                    "Focus Completion Alarm",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Continuous focus completion alarm until stopped"
                    enableVibration(true)
                }
                nm.createNotificationChannel(channel)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                action = "es.antonborri.home_widget.action.LAUNCH"
                data = Uri.parse("orbito://focus")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPi = PendingIntent.getActivity(
                context,
                90420,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val stopIntent = Intent(context, OrbitoFocusNotificationReceiver::class.java).apply {
                action = OrbitoFocusNotificationReceiver.ACTION_STOP_ALARM
            }
            val stopPi = PendingIntent.getBroadcast(
                context,
                90421,
                stopIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val notification = NotificationCompat.Builder(context, ALARM_CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_MAX)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setOngoing(true)
                .setAutoCancel(false)
                .setContentIntent(openPi)
                .setFullScreenIntent(openPi, true)
                .addAction(0, "Stop Alarm", stopPi)
                .build()

            nm.notify(ALARM_NOTIFICATION_ID, notification)
        } catch (_: Exception) {
        }
    }

    fun stopAlarm(context: Context, notifyFlutter: Boolean = true) {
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
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(ALARM_NOTIFICATION_ID)
        } catch (_: Exception) {
        }

        if (notifyFlutter) {
            onAlarmStoppedExternally?.invoke()
        }
    }

    fun updateRunningFocusNotification(
        context: Context,
        title: String,
        isRunning: Boolean,
        isCountdown: Boolean,
        targetEpochMs: Long,
        remainingSecs: Int
    ) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    RUNNING_CHANNEL_ID,
                    "Active Focus Timer",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Ongoing Focus session countdown and quick controls"
                    setSound(null, null)
                }
                nm.createNotificationChannel(channel)
            }

            val openIntent = Intent(context, MainActivity::class.java).apply {
                action = "es.antonborri.home_widget.action.LAUNCH"
                data = Uri.parse("orbito://focus")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPi = PendingIntent.getActivity(
                context,
                90430,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val toggleIntent = Intent(context, OrbitoFocusNotificationReceiver::class.java).apply {
                action = if (isRunning) {
                    OrbitoFocusNotificationReceiver.ACTION_FOCUS_PAUSE
                } else {
                    OrbitoFocusNotificationReceiver.ACTION_FOCUS_RESUME
                }
            }
            val togglePi = PendingIntent.getBroadcast(
                context,
                90431,
                toggleIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val add5Intent = Intent(context, OrbitoFocusNotificationReceiver::class.java).apply {
                action = OrbitoFocusNotificationReceiver.ACTION_FOCUS_ADD5
            }
            val add5Pi = PendingIntent.getBroadcast(
                context,
                90432,
                add5Intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val mins = (remainingSecs / 60).toString().padStart(2, '0')
            val secs = (remainingSecs % 60).toString().padStart(2, '0')
            val statusText = if (isRunning) "Focusing now" else "Paused • $mins:$secs"

            val builder = NotificationCompat.Builder(context, RUNNING_CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(statusText)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setContentIntent(openPi)
                .addAction(0, if (isRunning) "Pause" else "Resume", togglePi)
                .addAction(0, "+5m", add5Pi)

            if (isRunning && isCountdown && targetEpochMs > 0L) {
                builder.setWhen(targetEpochMs)
                    .setShowWhen(true)
                    .setUsesChronometer(true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    builder.setChronometerCountDown(true)
                }
            }

            nm.notify(RUNNING_FOCUS_NOTIFICATION_ID, builder.build())
        } catch (_: Exception) {
        }
    }

    fun cancelRunningFocusNotification(context: Context) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(RUNNING_FOCUS_NOTIFICATION_ID)
        } catch (_: Exception) {
        }
    }
}
