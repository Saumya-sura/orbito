package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoHabitWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_habit_widget).apply {
                val progressText = widgetData.getString("habit_progress_text", "0 of 0 Done")
                val habit1 = widgetData.getString("habit_item_1", "No active habits • Tap to add")
                val habit2 = widgetData.getString("habit_item_2", "")
                val habit3 = widgetData.getString("habit_item_3", "")
                val progressPercent = widgetData.getInt("habit_progress_percent", 0)

                setTextViewText(R.id.widget_progress_text, progressText)
                setTextViewText(R.id.widget_habit_1, habit1)
                setTextViewText(R.id.widget_habit_2, habit2)
                setTextViewText(R.id.widget_habit_3, habit3)
                setProgressBar(R.id.widget_progress_bar, 100, progressPercent, false)

                val openHabitsIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://habits")
                )
                setOnClickPendingIntent(R.id.widget_habits_header, openHabitsIntent)

                val refreshIntent = HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("orbito://bg/refresh")
                )
                setOnClickPendingIntent(R.id.widget_habits_refresh, refreshIntent)

                val rowIds = intArrayOf(R.id.widget_habit_1, R.id.widget_habit_2, R.id.widget_habit_3)
                for (i in rowIds.indices) {
                    val habitId = widgetData.getString("habit_item_id_$i", "") ?: ""
                    val rowIntent = if (habitId.isNotEmpty()) {
                        HomeWidgetBackgroundIntent.getBroadcast(
                            context,
                            Uri.parse("orbito://bg/toggle_habit?index=$i")
                        )
                    } else {
                        openHabitsIntent
                    }
                    setOnClickPendingIntent(rowIds[i], rowIntent)
                }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
