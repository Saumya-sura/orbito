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
        val hasActive = OrbitoWidgetSafe.readBoolean(widgetData, "focus_timer_active", false)
        val isRunning = OrbitoWidgetSafe.readBoolean(widgetData, "focus_timer_running", false)
        val isCountdown = OrbitoWidgetSafe.readBoolean(widgetData, "focus_timer_is_countdown", true)
        val remainingSecs = OrbitoWidgetSafe.readInt(widgetData, "focus_timer_remaining_secs", 0)
        val targetEpochMs = OrbitoWidgetSafe.readString(widgetData, "focus_timer_target_epoch_ms", "0").toLongOrNull() ?: 0L
        val startEpochMs = OrbitoWidgetSafe.readString(widgetData, "focus_timer_start_epoch_ms", "0").toLongOrNull() ?: 0L
        val timerTitle = OrbitoWidgetSafe.readString(widgetData, "focus_timer_title", "Focus Sprint")
        val rank = OrbitoWidgetSafe.readString(widgetData, "focus_rank_text", "Lv.1 Focus Initiate")
        val todayText = OrbitoWidgetSafe.readString(widgetData, "focus_today_text", "Today 0m")
        val weekText = OrbitoWidgetSafe.readString(widgetData, "focus_week_text", "Week 0m")
        val quotaText = OrbitoWidgetSafe.readString(widgetData, "focus_quota_text", "0% of 120m quota")
        val streakText = OrbitoWidgetSafe.readString(widgetData, "focus_streak_text", "0d streak")

        OrbitoWidgetSafe.updateIdsSafely("Focus", appWidgetIds) { appWidgetId ->
            val views = RemoteViews(context.packageName, R.layout.orbito_focus_widget).apply {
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
                }

                OrbitoWidgetIntents.background(
                    context,
                    if (isRunning) "orbito://bg/focus_pause" else "orbito://bg/focus_resume"
                )?.let { setOnClickPendingIntent(R.id.widget_focus_btn_toggle, it) }

                OrbitoWidgetIntents.background(context, "orbito://bg/focus_add5")
                    ?.let { setOnClickPendingIntent(R.id.widget_focus_btn_add5, it) }

                OrbitoWidgetIntents.activity(context, "orbito://focus")?.let { openFocusIntent ->
                    setOnClickPendingIntent(R.id.widget_focus_container, openFocusIntent)
                    setOnClickPendingIntent(R.id.widget_focus_summary_area, openFocusIntent)
                    setOnClickPendingIntent(R.id.widget_focus_live_banner, openFocusIntent)
                }

                OrbitoWidgetIntents.background(context, "orbito://bg/refresh")
                    ?.let { setOnClickPendingIntent(R.id.widget_focus_refresh, it) }

                OrbitoWidgetIntents.activity(context, "orbito://focus?mode=pomodoro")
                    ?.let { setOnClickPendingIntent(R.id.widget_focus_btn_pomodoro, it) }

                OrbitoWidgetIntents.activity(context, "orbito://focus?mode=customOwn")
                    ?.let { setOnClickPendingIntent(R.id.widget_focus_btn_solo, it) }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
