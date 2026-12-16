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
        val dateText = OrbitoWidgetSafe.readString(widgetData, "quick_capture_date_text", "TODAY")
        val morningStatus = OrbitoWidgetSafe.readString(widgetData, "quick_morning_status", "Morning ○")
        val eveningStatus = OrbitoWidgetSafe.readString(widgetData, "quick_evening_status", "Evening ○")

        OrbitoWidgetSafe.updateIdsSafely("QuickCapture", appWidgetIds) { appWidgetId ->
            val views = RemoteViews(context.packageName, R.layout.orbito_quick_capture_widget).apply {
                setTextViewText(R.id.widget_quick_capture_date, dateText)
                setTextViewText(R.id.widget_quick_morning_btn, morningStatus)
                setTextViewText(R.id.widget_quick_evening_btn, eveningStatus)

                OrbitoWidgetIntents.activity(context, "orbito://capture")
                    ?.let { setOnClickPendingIntent(R.id.widget_quick_capture_container, it) }

                OrbitoWidgetIntents.popup(context, WidgetQuickCaptureActivity::class.java, 4201)
                    ?.let { setOnClickPendingIntent(R.id.widget_quick_capture_btn, it) }

                OrbitoWidgetIntents.activity(context, "orbito://planner?routine=morning")
                    ?.let { setOnClickPendingIntent(R.id.widget_quick_morning_btn, it) }

                OrbitoWidgetIntents.activity(context, "orbito://planner?routine=evening")
                    ?.let { setOnClickPendingIntent(R.id.widget_quick_evening_btn, it) }

                OrbitoWidgetIntents.activity(context, "orbito://capture?mic=true")
                    ?.let { setOnClickPendingIntent(R.id.widget_quick_voice_btn, it) }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
