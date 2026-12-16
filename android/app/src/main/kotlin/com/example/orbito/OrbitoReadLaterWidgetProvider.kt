package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoReadLaterWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val estimate = OrbitoWidgetSafe.readString(widgetData, "read_later_estimate", "0-min read")
        val tags = OrbitoWidgetSafe.readString(widgetData, "read_later_tags", "#reading_list")
        val title = OrbitoWidgetSafe.readString(widgetData, "read_later_title", "All Caught Up")
        val subtext = OrbitoWidgetSafe.readString(widgetData, "read_later_subtext", "No stale reading items")

        OrbitoWidgetSafe.updateIdsSafely("ReadLater", appWidgetIds) { appWidgetId ->
            val views = RemoteViews(context.packageName, R.layout.orbito_read_later_widget).apply {
                setTextViewText(R.id.widget_read_later_estimate, estimate)
                setTextViewText(R.id.widget_read_later_tags, tags)
                setTextViewText(R.id.widget_read_later_title, title)
                setTextViewText(R.id.widget_read_later_subtext, subtext)

                OrbitoWidgetIntents.activity(context, "orbito://notes")
                    ?.let { setOnClickPendingIntent(R.id.widget_read_later_container, it) }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
