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
        val catalogRaw = OrbitoWidgetSafe.readString(widgetData, "notes_catalog_json", "[]")

        OrbitoWidgetSafe.updateIdsSafely("Note", appWidgetIds) { appWidgetId ->
            val selectedId = OrbitoWidgetSafe.readString(widgetData, "note_selected_id_$appWidgetId", "")
            var title = OrbitoWidgetSafe.readString(widgetData, "note_title", "Knowledge Base")
            var tag = OrbitoWidgetSafe.readString(widgetData, "note_tag", "#second_brain")
            var content = OrbitoWidgetSafe.readString(
                widgetData,
                "note_content",
                "No notes saved yet. Tap to capture your first insight."
            )
            var updated = OrbitoWidgetSafe.readString(widgetData, "note_updated", "Tap to open Notes")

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
                } catch (_: Throwable) {
                }
            }

            val views = RemoteViews(context.packageName, R.layout.orbito_note_widget).apply {
                setTextViewText(R.id.widget_note_title, title)
                setTextViewText(R.id.widget_note_tag, tag)
                setTextViewText(R.id.widget_note_content, content)
                setTextViewText(R.id.widget_note_updated, updated)

                OrbitoWidgetIntents.activity(context, "orbito://notes")
                    ?.let { setOnClickPendingIntent(R.id.widget_note_container, it) }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
