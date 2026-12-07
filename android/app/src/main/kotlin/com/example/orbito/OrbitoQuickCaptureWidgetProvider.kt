package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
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

                val popupIntent = OrbitoWidgetIntents.popup(
                    context,
                    WidgetQuickCaptureActivity::class.java,
                    4201
                )
                setOnClickPendingIntent(R.id.widget_quick_capture_container, popupIntent)
                setOnClickPendingIntent(R.id.widget_quick_capture_btn, popupIntent)

                setOnClickPendingIntent(
                    R.id.widget_quick_jarvis_btn,
                    OrbitoWidgetIntents.activity(context, "orbito://jarvis?listen=true")
                )

                setOnClickPendingIntent(
                    R.id.widget_quick_morning_btn,
                    OrbitoWidgetIntents.activity(context, "orbito://planner?routine=morning")
                )

                setOnClickPendingIntent(
                    R.id.widget_quick_evening_btn,
                    OrbitoWidgetIntents.activity(context, "orbito://planner?routine=evening")
                )

                setOnClickPendingIntent(
                    R.id.widget_quick_voice_btn,
                    OrbitoWidgetIntents.activity(context, "orbito://capture?mic=true")
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
