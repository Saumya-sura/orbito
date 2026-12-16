package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray

data class WidgetListEntry(
    val id: String,
    val display: String,
    val done: Boolean
)

/**
 * Shared RemoteViewsFactory backing scrollable Habits & Priorities home-screen widgets
 * with optional per-instance DayPart filtering.
 */
class OrbitoWidgetListFactory(
    private val context: Context,
    private val intent: Intent,
    private val isHabit: Boolean
) : RemoteViewsService.RemoteViewsFactory {

    private val items = mutableListOf<WidgetListEntry>()
    private val appWidgetId: Int = intent.getIntExtra(
        AppWidgetManager.EXTRA_APPWIDGET_ID,
        AppWidgetManager.INVALID_APPWIDGET_ID
    )

    override fun onCreate() {
        loadItems()
    }

    override fun onDataSetChanged() {
        loadItems()
    }

    private fun loadItems() {
        items.clear()
        try {
            val data = HomeWidgetPlugin.getData(context)
            val jsonKey = if (isHabit) "habit_items_json" else "task_items_json"
            val filterKey = if (isHabit) "habit_filter_$appWidgetId" else "task_filter_$appWidgetId"
            val filterDayPart = OrbitoWidgetSafe.readString(data, filterKey, "all")
            val rawJson = OrbitoWidgetSafe.readString(data, jsonKey, "[]")

            val array = JSONArray(rawJson)
            for (i in 0 until array.length()) {
                val obj = array.optJSONObject(i) ?: continue
                val id = obj.optString("id", "")
                val title = obj.optString("title", "")
                val done = obj.optBoolean("done", false)
                val dayPart = obj.optString("dayPart", "anytime")
                val dayPartLabel = obj.optString("dayPartLabel", "")
                if (filterDayPart != "all" && dayPart != filterDayPart) {
                    continue
                }
                val check = if (done) "✓" else "○"
                val tag = if (dayPart != "anytime" && dayPartLabel.isNotEmpty()) " [$dayPartLabel]" else ""
                val prefix = if (!isHabit && obj.has("index")) "${obj.optInt("index")}. " else ""
                items.add(
                    WidgetListEntry(
                        id = id,
                        display = "$check  $prefix$title$tag",
                        done = done
                    )
                )
            }
        } catch (_: Throwable) {
        }
    }

    override fun onDestroy() {
        items.clear()
    }

    override fun getCount(): Int = items.size

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.orbito_widget_list_row)
        if (position < 0 || position >= items.size) return views

        val item = items[position]
        views.setTextViewText(R.id.widget_list_row_text, item.display)
        views.setTextColor(
            R.id.widget_list_row_text,
            if (item.done) Color.parseColor("#646B66") else Color.parseColor("#1C1F1D")
        )

        val actionPath = if (isHabit) "toggle_habit" else "toggle_task"
        val fillInIntent = Intent().apply {
            this.data = Uri.parse("orbito://bg/$actionPath?id=${Uri.encode(item.id)}")
        }
        views.setOnClickFillInIntent(R.id.widget_list_row_root, fillInIntent)
        return views
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long = position.toLong()

    override fun hasStableIds(): Boolean = true
}
