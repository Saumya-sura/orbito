package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoTasksWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_tasks_widget).apply {
                val countText = widgetData.getString("tasks_count_text", "0/0 Done")
                val task1 = widgetData.getString("task_item_1", "No tasks planned today • Tap to add")
                val task2 = widgetData.getString("task_item_2", "")
                val task3 = widgetData.getString("task_item_3", "")
                val progressPercent = widgetData.getInt("tasks_progress_percent", 0)

                setTextViewText(R.id.widget_tasks_count, countText)
                setTextViewText(R.id.widget_task_1, task1)
                setTextViewText(R.id.widget_task_2, task2)
                setTextViewText(R.id.widget_task_3, task3)
                setProgressBar(R.id.widget_tasks_progress_bar, 100, progressPercent, false)

                val openPlannerIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://planner")
                )
                setOnClickPendingIntent(R.id.widget_tasks_header, openPlannerIntent)

                val refreshIntent = HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("orbito://bg/refresh")
                )
                setOnClickPendingIntent(R.id.widget_tasks_refresh, refreshIntent)

                val rowIds = intArrayOf(R.id.widget_task_1, R.id.widget_task_2, R.id.widget_task_3)
                for (i in rowIds.indices) {
                    val taskId = widgetData.getString("task_item_id_$i", "") ?: ""
                    val rowIntent = if (taskId.isNotEmpty()) {
                        HomeWidgetBackgroundIntent.getBroadcast(
                            context,
                            Uri.parse("orbito://bg/toggle_task?index=$i")
                        )
                    } else {
                        openPlannerIntent
                    }
                    setOnClickPendingIntent(rowIds[i], rowIntent)
                }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
