package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoConsistencyWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val streakText = OrbitoWidgetSafe.readString(widgetData, "streak_count_text", "0 DAYS STREAK")
        val summaryText = OrbitoWidgetSafe.readString(widgetData, "consistency_summary", "0 of 7 days completed this week")
        val dotIds = intArrayOf(
            R.id.dot_day_1,
            R.id.dot_day_2,
            R.id.dot_day_3,
            R.id.dot_day_4,
            R.id.dot_day_5,
            R.id.dot_day_6,
            R.id.dot_day_7
        )

        OrbitoWidgetSafe.updateIdsSafely("Consistency", appWidgetIds) { appWidgetId ->
            val views = RemoteViews(context.packageName, R.layout.orbito_consistency_widget).apply {
                setTextViewText(R.id.widget_streak_count, streakText)
                setTextViewText(R.id.widget_consistency_summary, summaryText)

                for (i in 0..6) {
                    val isDone = OrbitoWidgetSafe.readBoolean(widgetData, "consistency_day_${i + 1}", false)
                    setTextViewText(dotIds[i], if (isDone) "●" else "○")
                }

                OrbitoWidgetIntents.activity(context, "orbito://habits")
                    ?.let { setOnClickPendingIntent(R.id.widget_consistency_container, it) }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
