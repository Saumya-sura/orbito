package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoReadinessWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_readiness_widget).apply {
                val score = widgetData.getString("readiness_score_text", "100%")
                val status = widgetData.getString("readiness_status_text", "READY")
                val nextAction = widgetData.getString("readiness_next_action", "Tap to plan today's focus")
                val breakdown = widgetData.getString("readiness_breakdown_text", "Tasks 0/0 • Habits 0/0 • Focus 0m")

                setTextViewText(R.id.widget_readiness_score, score)
                setTextViewText(R.id.widget_readiness_status, status)
                setTextViewText(R.id.widget_readiness_next_action, nextAction)
                setTextViewText(R.id.widget_readiness_breakdown, breakdown)

                setOnClickPendingIntent(
                    R.id.widget_readiness_container,
                    OrbitoWidgetIntents.activity(context, "orbito://action/open")
                )

                setOnClickPendingIntent(
                    R.id.widget_readiness_jarvis_btn,
                    OrbitoWidgetIntents.activity(context, "orbito://jarvis?listen=true")
                )

                setOnClickPendingIntent(
                    R.id.widget_readiness_refresh,
                    OrbitoWidgetIntents.background(context, "orbito://bg/refresh")
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
