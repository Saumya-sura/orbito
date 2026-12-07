package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoHabitWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val progressText = widgetData.getString("habit_progress_text", "0 of 0 Done")
        val progressPercent = widgetData.getInt("habit_progress_percent", 0)

        for (appWidgetId in appWidgetIds) {
            val filter = widgetData.getString("habit_filter_$appWidgetId", "all") ?: "all"
            val titleLabel = if (filter != "all") {
                "ORBITO • HABITS [${filter.uppercase()}]"
            } else {
                "ORBITO • HABITS"
            }

            val serviceIntent = Intent(context, OrbitoHabitListService::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
            }

            val views = RemoteViews(context.packageName, R.layout.orbito_habit_widget).apply {
                setTextViewText(R.id.widget_title, titleLabel)
                setTextViewText(R.id.widget_progress_text, progressText)
                setProgressBar(R.id.widget_progress_bar, 100, progressPercent, false)

                setRemoteAdapter(R.id.widget_habits_list, serviceIntent)
                setEmptyView(R.id.widget_habits_list, R.id.widget_habits_empty)
                setPendingIntentTemplate(
                    R.id.widget_habits_list,
                    OrbitoWidgetIntents.backgroundTemplate(context, 4101)
                )

                val openHabitsIntent = OrbitoWidgetIntents.activity(context, "orbito://habits")
                setOnClickPendingIntent(R.id.widget_container, openHabitsIntent)
                setOnClickPendingIntent(R.id.widget_habits_header, openHabitsIntent)
                setOnClickPendingIntent(R.id.widget_habits_empty, openHabitsIntent)

                setOnClickPendingIntent(
                    R.id.widget_habits_refresh,
                    OrbitoWidgetIntents.background(context, "orbito://bg/refresh")
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
            appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetId, R.id.widget_habits_list)
        }
    }
}
