package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoQuickCaptureWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_quick_capture_widget).apply {
                val dateText = widgetData.getString("quick_capture_date_text", "TODAY")
                val morningStatus = widgetData.getString("quick_morning_status", "Morning ○")
                val eveningStatus = widgetData.getString("quick_evening_status", "Evening ○")

                setTextViewText(R.id.widget_quick_capture_date, dateText)
                setTextViewText(R.id.widget_quick_morning_btn, morningStatus)
                setTextViewText(R.id.widget_quick_evening_btn, eveningStatus)

                setOnClickPendingIntent(
                    R.id.widget_quick_capture_btn,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("orbito://capture")
                    )
                )

                setOnClickPendingIntent(
                    R.id.widget_quick_morning_btn,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("orbito://planner?routine=morning")
                    )
                )

                setOnClickPendingIntent(
                    R.id.widget_quick_evening_btn,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("orbito://planner?routine=evening")
                    )
                )

                setOnClickPendingIntent(
                    R.id.widget_quick_jarvis_btn,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("orbito://jarvis")
                    )
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
