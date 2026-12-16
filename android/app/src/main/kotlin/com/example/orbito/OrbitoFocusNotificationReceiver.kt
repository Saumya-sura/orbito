package com.example.orbito

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Handles inline notification actions (`Stop Alarm`, lock-screen Focus `Pause/Resume/+5m/Complete`,
 * and actionable Task/Habit reminders `Mark Done` & `Snooze 30m`).
 */
class OrbitoFocusNotificationReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_STOP_ALARM = "com.example.orbito.ACTION_STOP_ALARM"
        const val ACTION_FOCUS_PAUSE = "com.example.orbito.ACTION_FOCUS_PAUSE"
        const val ACTION_FOCUS_RESUME = "com.example.orbito.ACTION_FOCUS_RESUME"
        const val ACTION_FOCUS_ADD5 = "com.example.orbito.ACTION_FOCUS_ADD5"
        const val ACTION_FOCUS_COMPLETE = "com.example.orbito.ACTION_FOCUS_COMPLETE"
        const val ACTION_REMINDER_DONE = "com.example.orbito.ACTION_REMINDER_DONE"
        const val ACTION_REMINDER_SNOOZE = "com.example.orbito.ACTION_REMINDER_SNOOZE"
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_STOP_ALARM -> {
                OrbitoAlarmPlayer.stopAlarm(context, notifyFlutter = true)
            }
            ACTION_FOCUS_PAUSE -> dispatchFocusControl(context, "pause")
            ACTION_FOCUS_RESUME -> dispatchFocusControl(context, "resume")
            ACTION_FOCUS_ADD5 -> dispatchFocusControl(context, "add5")
            ACTION_FOCUS_COMPLETE -> dispatchFocusControl(context, "complete")
            ACTION_REMINDER_DONE -> handleReminderMarkDone(context, intent)
            ACTION_REMINDER_SNOOZE -> handleReminderSnooze(context, intent)
        }
    }

    private fun dispatchFocusControl(context: Context, actionKey: String) {
        val foregroundHandler = OrbitoAlarmPlayer.onFocusControlAction
        if (foregroundHandler != null) {
            foregroundHandler.invoke(actionKey)
            return
        }
        try {
            OrbitoWidgetIntents.background(context, "orbito://bg/focus_$actionKey")?.send()
        } catch (_: Exception) {
        }
    }

    private fun handleReminderMarkDone(context: Context, intent: Intent) {
        val notificationId = intent.getIntExtra("notificationId", -1)
        cancelNotification(context, notificationId)
        val itemId = intent.getStringExtra("itemId") ?: ""
        val itemKind = intent.getStringExtra("itemKind") ?: "task"
        if (itemId.isEmpty() || itemId == "demo_sample") return

        val bgUri = if (itemKind == "habit") {
            "orbito://bg/toggle_habit?id=${android.net.Uri.encode(itemId)}"
        } else {
            "orbito://bg/toggle_task?id=${android.net.Uri.encode(itemId)}"
        }
        try {
            OrbitoWidgetIntents.background(context, bgUri)?.send()
        } catch (_: Exception) {
        }
    }

    private fun handleReminderSnooze(context: Context, intent: Intent) {
        val notificationId = intent.getIntExtra("notificationId", 9150)
        cancelNotification(context, notificationId)

        val snoozeMs = 30L * 60L * 1000L
        val triggerAt = System.currentTimeMillis() + snoozeMs
        val alarmIntent = Intent(context.applicationContext, OrbitoReminderReceiver::class.java).apply {
            putExtra("notificationId", notificationId)
            putExtra("title", intent.getStringExtra("title") ?: "Orbito Reminder")
            putExtra("body", intent.getStringExtra("body") ?: "Snoozed reminder check-in.")
            putExtra("routeUri", intent.getStringExtra("routeUri") ?: "orbito://focus")
            putExtra("actionType", intent.getStringExtra("actionType") ?: "notification")
            putExtra("itemId", intent.getStringExtra("itemId") ?: "")
            putExtra("itemKind", intent.getStringExtra("itemKind") ?: "")
            putExtra("focusMinutes", intent.getIntExtra("focusMinutes", 25))
        }

        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = PendingIntent.getBroadcast(
                context.applicationContext,
                notificationId,
                alarmIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                try {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                } catch (_: SecurityException) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }
            } else {
                am.set(AlarmManager.RTC_WAKEUP, triggerAt, pi)
            }
        } catch (_: Exception) {
        }
    }

    private fun cancelNotification(context: Context, notificationId: Int) {
        if (notificationId <= 0) return
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(notificationId)
        } catch (_: Exception) {
        }
    }
}
