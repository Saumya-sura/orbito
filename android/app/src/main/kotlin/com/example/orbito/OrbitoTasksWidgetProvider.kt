package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoTasksWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val countText = widgetData.getString("tasks_count_text", "0/0 Done")
        val progressPercent = widgetData.getInt("tasks_progress_percent", 0)

        for (appWidgetId in appWidgetIds) {
            val filter = widgetData.getString("task_filter_$appWidgetId", "all") ?: "all"
            val titleLabel = if (filter != "all") {
                "ORBITO • PRIORITIES [${filter.uppercase()}]"
            } else {
                "ORBITO • PRIORITIES"
            }

            val serviceIntent = Intent(context, OrbitoTasksListService::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
            }

            val views = RemoteViews(context.packageName, R.layout.orbito_tasks_widget).apply {
                setTextViewText(R.id.widget_tasks_title, titleLabel)
                setTextViewText(R.id.widget_tasks_count, countText)
                setProgressBar(R.id.widget_tasks_progress_bar, 100, progressPercent, false)

                setRemoteAdapter(R.id.widget_tasks_list, serviceIntent)
                setEmptyView(R.id.widget_tasks_list, R.id.widget_tasks_empty)
                setPendingIntentTemplate(
                    R.id.widget_tasks_list,
                    OrbitoWidgetIntents.backgroundTemplate(context, 4102)
                )

                val openPlannerIntent = OrbitoWidgetIntents.activity(context, "orbito://planner")
                setOnClickPendingIntent(R.id.widget_tasks_container, openPlannerIntent)
                setOnClickPendingIntent(R.id.widget_tasks_header, openPlannerIntent)
                setOnClickPendingIntent(R.id.widget_tasks_empty, openPlannerIntent)

                setOnClickPendingIntent(
                    R.id.widget_tasks_refresh,
                    OrbitoWidgetIntents.background(context, "orbito://bg/refresh")
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
            appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetId, R.id.widget_tasks_list)
        }
    }
}
