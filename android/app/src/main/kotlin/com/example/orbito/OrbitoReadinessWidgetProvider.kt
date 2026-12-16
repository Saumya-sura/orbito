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
        val score = OrbitoWidgetSafe.readString(widgetData, "readiness_score_text", "100%")
        val status = OrbitoWidgetSafe.readString(widgetData, "readiness_status_text", "READY")
        val nextAction = OrbitoWidgetSafe.readString(widgetData, "readiness_next_action", "Tap to plan today's focus")
        val breakdown = OrbitoWidgetSafe.readString(widgetData, "readiness_breakdown_text", "Tasks 0/0 • Habits 0/0 • Focus 0m")

        OrbitoWidgetSafe.updateIdsSafely("Readiness", appWidgetIds) { appWidgetId ->
            val views = RemoteViews(context.packageName, R.layout.orbito_readiness_widget).apply {
                setTextViewText(R.id.widget_readiness_score, score)
                setTextViewText(R.id.widget_readiness_status, status)
                setTextViewText(R.id.widget_readiness_next_action, nextAction)
                setTextViewText(R.id.widget_readiness_breakdown, breakdown)

                OrbitoWidgetIntents.activity(context, "orbito://action/open")
                    ?.let { setOnClickPendingIntent(R.id.widget_readiness_container, it) }

                OrbitoWidgetIntents.activity(context, "orbito://focus")
                    ?.let { setOnClickPendingIntent(R.id.widget_readiness_focus_btn, it) }

                OrbitoWidgetIntents.background(context, "orbito://bg/refresh")
                    ?.let { setOnClickPendingIntent(R.id.widget_readiness_refresh, it) }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
