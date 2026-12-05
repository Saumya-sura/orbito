package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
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

                val voiceIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://jarvis")
                )
                setOnClickPendingIntent(R.id.dock_action_voice, voiceIntent)

                val focusIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://focus?mode=pomodoro")
                )
                setOnClickPendingIntent(R.id.dock_action_focus, focusIntent)

                val sweepIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://planner")
                )
                setOnClickPendingIntent(R.id.dock_action_sweep, sweepIntent)

                val openIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://action/open")
                )
                setOnClickPendingIntent(R.id.dock_action_open, openIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
