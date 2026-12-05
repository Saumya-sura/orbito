package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoConsistencyWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_consistency_widget).apply {
                val streakText = widgetData.getString("streak_count_text", "0 DAYS STREAK")
                val summaryText = widgetData.getString("consistency_summary", "0 of 7 days completed this week")

                setTextViewText(R.id.widget_streak_count, streakText)
                setTextViewText(R.id.widget_consistency_summary, summaryText)

                val dotIds = intArrayOf(
                    R.id.dot_day_1,
                    R.id.dot_day_2,
                    R.id.dot_day_3,
                    R.id.dot_day_4,
                    R.id.dot_day_5,
                    R.id.dot_day_6,
                    R.id.dot_day_7
                )

                for (i in 0..6) {
                    val isDone = widgetData.getBoolean("consistency_day_${i + 1}", false)
                    setTextViewText(dotIds[i], if (isDone) "●" else "○")
                }

                val openHabitsIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://habits")
                )
                setOnClickPendingIntent(R.id.widget_consistency_container, openHabitsIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
