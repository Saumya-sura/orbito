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
        val progressText = OrbitoWidgetSafe.readString(widgetData, "habit_progress_text", "0 of 0 Done")
        val progressPercent = OrbitoWidgetSafe.readInt(widgetData, "habit_progress_percent", 0).coerceIn(0, 100)

        OrbitoWidgetSafe.updateIdsSafely("Habits", appWidgetIds) { appWidgetId ->
            val filter = OrbitoWidgetSafe.readString(widgetData, "habit_filter_$appWidgetId", "all")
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
                OrbitoWidgetIntents.backgroundTemplate(context, 4101)
                    ?.let { setPendingIntentTemplate(R.id.widget_habits_list, it) }

                OrbitoWidgetIntents.activity(context, "orbito://habits")?.let { openHabitsIntent ->
                    setOnClickPendingIntent(R.id.widget_container, openHabitsIntent)
                    setOnClickPendingIntent(R.id.widget_habits_header, openHabitsIntent)
                    setOnClickPendingIntent(R.id.widget_habits_empty, openHabitsIntent)
                }

                OrbitoWidgetIntents.background(context, "orbito://bg/refresh")
                    ?.let { setOnClickPendingIntent(R.id.widget_habits_refresh, it) }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
            appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetId, R.id.widget_habits_list)
        }
    }
}
