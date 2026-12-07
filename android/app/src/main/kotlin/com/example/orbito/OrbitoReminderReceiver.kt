package com.example.orbito

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat

class OrbitoReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val actionType = intent.getStringExtra("actionType") ?: "notification"
        if (actionType == "midnight_widget_reset") {
            try {
                OrbitoWidgetIntents.background(context, "orbito://bg/refresh").send()
            } catch (_: Exception) {
            }
            return
        }

        val title = intent.getStringExtra("title") ?: "Orbito Reminder"
        val body = intent.getStringExtra("body") ?: "Time to check in with Orbito."
        val notificationId = intent.getIntExtra("notificationId", 9101)
        val routeUri = intent.getStringExtra("routeUri") ?: "orbito://focus"

        // Focus work or break completion in background/screen-off rings continuously until Stop is tapped
        if (actionType == "focus_alarm" || notificationId == 9101) {
            OrbitoAlarmPlayer.cancelRunningFocusNotification(context)
            OrbitoAlarmPlayer.startAlarm(context, title, body)
            return
        }

        val channelId = "orbito_scheduled_reminders"
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    channelId,
                    "Orbito Focus & Ritual Reminders",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Scheduled focus completion alerts and daily startup/shutdown reminders"
                    enableVibration(true)
                }
                nm.createNotificationChannel(channel)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                data = Uri.parse(routeUri)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                notificationId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val notification = NotificationCompat.Builder(context, channelId)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()

            nm.notify(notificationId, notification)
        } catch (_: Exception) {
        }
    }
}
