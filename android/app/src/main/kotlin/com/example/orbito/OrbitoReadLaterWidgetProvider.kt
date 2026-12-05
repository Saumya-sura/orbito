package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoReadLaterWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_read_later_widget).apply {
                val estimate = widgetData.getString("read_later_estimate", "0-min read")
                val tags = widgetData.getString("read_later_tags", "#reading_list")
                val title = widgetData.getString("read_later_title", "All Caught Up")
                val subtext = widgetData.getString("read_later_subtext", "No stale reading items")

                setTextViewText(R.id.widget_read_later_estimate, estimate)
                setTextViewText(R.id.widget_read_later_tags, tags)
                setTextViewText(R.id.widget_read_later_title, title)
                setTextViewText(R.id.widget_read_later_subtext, subtext)

                val launchIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://action/read_later")
                )
                setOnClickPendingIntent(R.id.widget_read_later_container, launchIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
