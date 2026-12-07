package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoJarvisDockWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_jarvis_dock_widget).apply {
                val status = widgetData.getString("jarvis_dock_status", "JARVIS • HUD")
                val headline = widgetData.getString("jarvis_dock_headline", "Systems Online • Tap to Command")

                setTextViewText(R.id.widget_jarvis_status, status)
                setTextViewText(R.id.widget_jarvis_headline, headline)

                val openJarvisIntent = OrbitoWidgetIntents.activity(context, "orbito://jarvis")
                setOnClickPendingIntent(R.id.widget_jarvis_container, openJarvisIntent)
                setOnClickPendingIntent(R.id.dock_action_open, openJarvisIntent)

                setOnClickPendingIntent(
                    R.id.dock_action_voice,
                    OrbitoWidgetIntents.activity(context, "orbito://jarvis?listen=true")
                )

                setOnClickPendingIntent(
                    R.id.dock_action_focus,
                    OrbitoWidgetIntents.activity(context, "orbito://focus?mode=pomodoro")
                )

                setOnClickPendingIntent(
                    R.id.dock_action_sweep,
                    OrbitoWidgetIntents.activity(context, "orbito://planner")
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
