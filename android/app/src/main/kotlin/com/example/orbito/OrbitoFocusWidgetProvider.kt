package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoFocusWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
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

                val openFocusIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://focus")
                )
                setOnClickPendingIntent(R.id.widget_focus_summary_area, openFocusIntent)

                val refreshIntent = HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("orbito://bg/refresh")
                )
                setOnClickPendingIntent(R.id.widget_focus_refresh, refreshIntent)

                val pomodoroIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://focus?mode=pomodoro")
                )
                setOnClickPendingIntent(R.id.widget_focus_btn_pomodoro, pomodoroIntent)

                val soloIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://focus?mode=customOwn")
                )
                setOnClickPendingIntent(R.id.widget_focus_btn_solo, soloIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
