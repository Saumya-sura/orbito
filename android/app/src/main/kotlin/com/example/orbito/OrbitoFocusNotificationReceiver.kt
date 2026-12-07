package com.example.orbito

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Handles inline notification actions (`Stop Alarm`, `Pause`, `Resume`, `+5m`).
 */
class OrbitoFocusNotificationReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_STOP_ALARM = "com.example.orbito.ACTION_STOP_ALARM"
        const val ACTION_FOCUS_PAUSE = "com.example.orbito.ACTION_FOCUS_PAUSE"
        const val ACTION_FOCUS_RESUME = "com.example.orbito.ACTION_FOCUS_RESUME"
        const val ACTION_FOCUS_ADD5 = "com.example.orbito.ACTION_FOCUS_ADD5"
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_STOP_ALARM -> {
                OrbitoAlarmPlayer.stopAlarm(context, notifyFlutter = true)
            }
            ACTION_FOCUS_PAUSE -> {
                try {
                    OrbitoWidgetIntents.background(context, "orbito://bg/focus_pause").send()
                } catch (_: Exception) {
                }
            }
            ACTION_FOCUS_RESUME -> {
                try {
                    OrbitoWidgetIntents.background(context, "orbito://bg/focus_resume").send()
                } catch (_: Exception) {
                }
            }
            ACTION_FOCUS_ADD5 -> {
                try {
                    OrbitoWidgetIntents.background(context, "orbito://bg/focus_add5").send()
                } catch (_: Exception) {
                }
            }
        }
    }
}
