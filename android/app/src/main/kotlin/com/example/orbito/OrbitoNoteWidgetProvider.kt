package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray

class OrbitoNoteWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val catalogRaw = widgetData.getString("notes_catalog_json", "[]") ?: "[]"

        for (appWidgetId in appWidgetIds) {
            val selectedId = widgetData.getString("note_selected_id_$appWidgetId", "") ?: ""
            var title = widgetData.getString("note_title", "Knowledge Base")
            var tag = widgetData.getString("note_tag", "#second_brain")
            var content = widgetData.getString("note_content", "No notes saved yet. Tap to capture your first insight.")
            var updated = widgetData.getString("note_updated", "Tap to open Notes")

            if (selectedId.isNotEmpty()) {
                try {
                    val arr = JSONArray(catalogRaw)
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        if (obj.optString("id") == selectedId) {
                            title = obj.optString("title", title)
                            tag = obj.optString("tag", tag)
                            content = obj.optString("content", content)
                            updated = obj.optString("updated", updated)
                            break
                        }
                    }
                } catch (_: Exception) {
                }
            }

            val views = RemoteViews(context.packageName, R.layout.orbito_note_widget).apply {
                setTextViewText(R.id.widget_note_title, title)
                setTextViewText(R.id.widget_note_tag, tag)
                setTextViewText(R.id.widget_note_content, content)
                setTextViewText(R.id.widget_note_updated, updated)

                setOnClickPendingIntent(
                    R.id.widget_note_container,
                    OrbitoWidgetIntents.activity(context, "orbito://notes")
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
