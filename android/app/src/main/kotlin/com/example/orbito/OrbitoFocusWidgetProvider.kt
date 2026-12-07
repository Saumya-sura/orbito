package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoFocusWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val hasActive = widgetData.getBoolean("focus_timer_active", false)
        val isRunning = widgetData.getBoolean("focus_timer_running", false)
        val isCountdown = widgetData.getBoolean("focus_timer_is_countdown", true)
        val remainingSecs = widgetData.getInt("focus_timer_remaining_secs", 0)
        val targetEpochMs = widgetData.getString("focus_timer_target_epoch_ms", "0")?.toLongOrNull() ?: 0L
        val startEpochMs = widgetData.getString("focus_timer_start_epoch_ms", "0")?.toLongOrNull() ?: 0L
        val timerTitle = widgetData.getString("focus_timer_title", "Focus Sprint") ?: "Focus Sprint"

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_focus_widget).apply {
                val rank = widgetData.getString("focus_rank_text", "Lv.1 Focus Initiate")
                val todayText = widgetData.getString("focus_today_text", "Today 0m")
                val weekText = widgetData.getString("focus_week_text", "Week 0m")
                val quotaText = widgetData.getString("focus_quota_text", "0% of 120m quota")
                val streakText = widgetData.getString("focus_streak_text", "0d streak")

                setTextViewText(R.id.widget_focus_rank, rank)
                setTextViewText(R.id.widget_focus_today, todayText)
                setTextViewText(R.id.widget_focus_week, "$weekText • $streakText")
                setTextViewText(R.id.widget_focus_quota, quotaText)

                if (hasActive) {
                    setViewVisibility(R.id.widget_focus_live_banner, View.VISIBLE)
                    setViewVisibility(R.id.widget_focus_live_actions, View.VISIBLE)
                    setViewVisibility(R.id.widget_focus_idle_actions, View.GONE)
                    setTextViewText(R.id.widget_focus_live_title, timerTitle)
                    setTextViewText(R.id.widget_focus_btn_toggle, if (isRunning) "Pause" else "Resume")
                    if (isRunning) {
                        setViewVisibility(R.id.widget_focus_paused_text, View.GONE)
                        setViewVisibility(R.id.widget_focus_chronometer, View.VISIBLE)
                        val nowElapsed = SystemClock.elapsedRealtime()
                        val nowWall = System.currentTimeMillis()
                        val base = if (isCountdown && targetEpochMs > 0L) {
                            nowElapsed + (targetEpochMs - nowWall)
                        } else if (!isCountdown && startEpochMs > 0L) {
                            nowElapsed - (nowWall - startEpochMs)
                        } else {
                            nowElapsed + (remainingSecs * 1000L)
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            setChronometerCountDown(R.id.widget_focus_chronometer, isCountdown)
                        }
                        setChronometer(R.id.widget_focus_chronometer, base, null, true)
                    } else {
                        setViewVisibility(R.id.widget_focus_chronometer, View.GONE)
                        setViewVisibility(R.id.widget_focus_paused_text, View.VISIBLE)
                        val mins = (remainingSecs / 60).toString().padStart(2, '0')
                        val secs = (remainingSecs % 60).toString().padStart(2, '0')
                        setTextViewText(R.id.widget_focus_paused_text, "PAUSED $mins:$secs")
                    }
                } else {
                    setViewVisibility(R.id.widget_focus_live_banner, View.GONE)
                    setViewVisibility(R.id.widget_focus_live_actions, View.GONE)
                    setViewVisibility(R.id.widget_focus_idle_actions, View.VISIBLE)
                    setChronometer(R.id.widget_focus_chronometer, SystemClock.elapsedRealtime(), null, false)
                }

                setOnClickPendingIntent(
                    R.id.widget_focus_btn_toggle,
                    OrbitoWidgetIntents.background(
                        context,
                        if (isRunning) "orbito://bg/focus_pause" else "orbito://bg/focus_resume"
                    )
                )
                setOnClickPendingIntent(
                    R.id.widget_focus_btn_add5,
                    OrbitoWidgetIntents.background(context, "orbito://bg/focus_add5")
                )

                val openFocusIntent = OrbitoWidgetIntents.activity(context, "orbito://focus")
                setOnClickPendingIntent(R.id.widget_focus_container, openFocusIntent)
                setOnClickPendingIntent(R.id.widget_focus_summary_area, openFocusIntent)
                setOnClickPendingIntent(R.id.widget_focus_live_banner, openFocusIntent)

                setOnClickPendingIntent(
                    R.id.widget_focus_refresh,
                    OrbitoWidgetIntents.background(context, "orbito://bg/refresh")
                )

                setOnClickPendingIntent(
                    R.id.widget_focus_btn_pomodoro,
                    OrbitoWidgetIntents.activity(context, "orbito://focus?mode=pomodoro")
                )

                setOnClickPendingIntent(
                    R.id.widget_focus_btn_solo,
                    OrbitoWidgetIntents.activity(context, "orbito://focus?mode=customOwn")
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
