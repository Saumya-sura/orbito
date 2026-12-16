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
                OrbitoWidgetIntents.background(context, "orbito://bg/refresh")?.send()
            } catch (_: Exception) {
            }
            return
        }

        val title = intent.getStringExtra("title") ?: "Orbito Reminder"
        val body = intent.getStringExtra("body") ?: "Time to check in with Orbito."
        val notificationId = intent.getIntExtra("notificationId", 9101)
        val routeUri = intent.getStringExtra("routeUri") ?: "orbito://focus"
        val itemId = intent.getStringExtra("itemId") ?: ""
        val itemKind = intent.getStringExtra("itemKind") ?: ""
        val focusMinutes = intent.getIntExtra("focusMinutes", 25)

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
                    description = "Interactive task, habit & ritual reminders with quick actions"
                    enableVibration(true)
                    lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                }
                nm.createNotificationChannel(channel)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                action = "es.antonborri.home_widget.action.LAUNCH"
                data = Uri.parse(routeUri)
                putExtra("cancelNotificationId", notificationId)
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

            val builder = NotificationCompat.Builder(context, channelId)
                .setSmallIcon(R.drawable.ic_stat_orbito)
                .setColor(0xFF38BDF8.toInt())
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)

            val baseReq = (notificationId and 0x03FFFFFF) * 10

            // Action button 2: Snooze 30m (shared across item & ritual reminders)
            val snoozeIntent = Intent(context, OrbitoFocusNotificationReceiver::class.java).apply {
                action = OrbitoFocusNotificationReceiver.ACTION_REMINDER_SNOOZE
                putExtra("notificationId", notificationId)
                putExtra("title", title)
                putExtra("body", body)
                putExtra("routeUri", routeUri)
                putExtra("actionType", actionType)
                putExtra("itemId", itemId)
                putExtra("itemKind", itemKind)
                putExtra("focusMinutes", focusMinutes)
            }
            val snoozePi = PendingIntent.getBroadcast(
                context,
                baseReq + 2,
                snoozeIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            // Action button 3: Launch Focus sprint right from the notification shade
            val focusRoute = if (itemKind == "task" && itemId.isNotEmpty() && itemId != "demo_sample") {
                "orbito://focus?mode=pomodoro&taskId=${Uri.encode(itemId)}&title=${Uri.encode(title)}&minutes=$focusMinutes"
            } else {
                "orbito://focus?mode=pomodoro&title=${Uri.encode(title)}&minutes=$focusMinutes"
            }
            val focusIntent = Intent(context, MainActivity::class.java).apply {
                action = "es.antonborri.home_widget.action.LAUNCH"
                data = Uri.parse(focusRoute)
                putExtra("cancelNotificationId", notificationId)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val focusPi = PendingIntent.getActivity(
                context,
                baseReq + 3,
                focusIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            if ((itemKind == "task" || itemKind == "habit") && itemId.isNotEmpty()) {
                val doneIntent = Intent(context, OrbitoFocusNotificationReceiver::class.java).apply {
                    action = OrbitoFocusNotificationReceiver.ACTION_REMINDER_DONE
                    putExtra("notificationId", notificationId)
                    putExtra("itemId", itemId)
                    putExtra("itemKind", itemKind)
                }
                val donePi = PendingIntent.getBroadcast(
                    context,
                    baseReq + 1,
                    doneIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                builder.addAction(0, "Mark Done", donePi)
                builder.addAction(0, "Snooze 30m", snoozePi)
                builder.addAction(0, "${focusMinutes}m Focus", focusPi)
            } else if (notificationId == 9103) {
                // Evening Shutdown -> quick Worklog Copy / Wrap Up / Snooze 30m
                val worklogIntent = Intent(context, MainActivity::class.java).apply {
                    action = "es.antonborri.home_widget.action.LAUNCH"
                    data = Uri.parse("orbito://insights?action=worklog")
                    putExtra("cancelNotificationId", notificationId)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                val worklogPi = PendingIntent.getActivity(
                    context,
                    baseReq + 4,
                    worklogIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                builder.addAction(0, "Copy Worklog", worklogPi)
                builder.addAction(0, "Snooze 30m", snoozePi)
                builder.addAction(0, "25m Focus", focusPi)
            } else {
                builder.addAction(0, "Snooze 30m", snoozePi)
                builder.addAction(0, "25m Focus", focusPi)
            }

            nm.notify(notificationId, builder.build())
        } catch (_: Exception) {
        }
    }
}
