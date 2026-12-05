package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoNoteWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_note_widget).apply {
                val title = widgetData.getString("note_title", "Knowledge Base")
                val tag = widgetData.getString("note_tag", "#second_brain")
                val content = widgetData.getString("note_content", "No notes saved yet. Tap to capture your first insight.")
                val updated = widgetData.getString("note_updated", "Tap to open Notes")

                setTextViewText(R.id.widget_note_title, title)
                setTextViewText(R.id.widget_note_tag, tag)
                setTextViewText(R.id.widget_note_content, content)
                setTextViewText(R.id.widget_note_updated, updated)

                val openNotesIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://notes")
                )
                setOnClickPendingIntent(R.id.widget_note_container, openNotesIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
