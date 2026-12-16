package com.example.orbito

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Bundle
import android.view.Gravity
import android.widget.LinearLayout
import android.widget.TextView
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray

/**
 * Shared per-instance widget configuration activity for Habits, Priorities (DayPart filter),
 * and Second Brain Note (pin specific note per widget instance).
 */
class OrbitoWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            window.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
        } catch (_: Throwable) {
        }
        setResult(RESULT_CANCELED)
        try {
            setContentView(R.layout.activity_widget_configure)
        } catch (_: Throwable) {
            finish()
            return
        }

        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val awm = AppWidgetManager.getInstance(this)
        val info = try {
            awm.getAppWidgetInfo(appWidgetId)
        } catch (_: Throwable) {
            null
        }
        val providerClassName = info?.provider?.shortClassName ?: ""

        val titleView = findViewById<TextView>(R.id.configure_title)
        val subtitleView = findViewById<TextView>(R.id.configure_subtitle)
        val container = findViewById<LinearLayout>(R.id.configure_options_container)
        findViewById<TextView>(R.id.configure_cancel_btn).setOnClickListener { finish() }

        val data = HomeWidgetPlugin.getData(this)

        if (providerClassName.contains("NoteWidgetProvider")) {
            titleView.text = "PIN KNOWLEDGE NOTE"
            subtitleView.text = "Select a specific note for this widget, or track your latest edited note:"
            addOptionButton(container, "Latest Edited Note (Auto)", primary = true) {
                data.edit().putString("note_selected_id_$appWidgetId", "").commit()
                OrbitoNoteWidgetProvider().onUpdate(this, awm, intArrayOf(appWidgetId), data)
                finishWithResult()
            }
            val rawCatalog = OrbitoWidgetSafe.readString(data, "notes_catalog_json", "[]")
            try {
                val arr = JSONArray(rawCatalog)
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val id = obj.optString("id")
                    val title = obj.optString("title", "Untitled Note")
                    val tag = obj.optString("tag", "")
                    val label = if (tag.isNotEmpty()) "$title  ($tag)" else title
                    addOptionButton(container, label) {
                        data.edit().putString("note_selected_id_$appWidgetId", id).commit()
                        OrbitoNoteWidgetProvider().onUpdate(this, awm, intArrayOf(appWidgetId), data)
                        finishWithResult()
                    }
                }
            } catch (_: Exception) {
            }
        } else {
            val isHabit = providerClassName.contains("HabitWidgetProvider")
            titleView.text = if (isHabit) "CONFIGURE HABITS WINDOW" else "CONFIGURE PRIORITIES WINDOW"
            subtitleView.text = "Show items for All Day, or lock this widget to a specific DayPart:"

            val filterKey = if (isHabit) "habit_filter_$appWidgetId" else "task_filter_$appWidgetId"
            val options = listOf(
                "all" to "All Day (Full Scrollable List)",
                "morning" to "Morning Stack",
                "afternoon" to "Afternoon Stack",
                "evening" to "Evening Stack",
                "night" to "Night Stack"
            )
            for ((value, label) in options) {
                addOptionButton(container, label, primary = value == "all") {
                    data.edit().putString(filterKey, value).commit()
                    if (isHabit) {
                        OrbitoHabitWidgetProvider().onUpdate(this, awm, intArrayOf(appWidgetId), data)
                    } else {
                        OrbitoTasksWidgetProvider().onUpdate(this, awm, intArrayOf(appWidgetId), data)
                    }
                    finishWithResult()
                }
            }
        }
    }

    private fun addOptionButton(
        container: LinearLayout,
        label: String,
        primary: Boolean = false,
        onClick: () -> Unit
    ) {
        val btn = TextView(this).apply {
            text = label
            textSize = 13f
            gravity = Gravity.START or Gravity.CENTER_VERTICAL
            setTextColor(if (primary) Color.WHITE else Color.parseColor("#1C1F1D"))
            setBackgroundResource(if (primary) R.drawable.widget_btn_primary else R.drawable.widget_btn_soft_light)
            val hPad = (14 * resources.displayMetrics.density).toInt()
            val vPad = (11 * resources.displayMetrics.density).toInt()
            setPadding(hPad, vPad, hPad, vPad)
            val lp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                bottomMargin = (8 * resources.displayMetrics.density).toInt()
            }
            layoutParams = lp
            setOnClickListener { onClick() }
        }
        container.addView(btn)
    }

    private fun finishWithResult() {
        val resultValue = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
        setResult(RESULT_OK, resultValue)
        finish()
    }
}
