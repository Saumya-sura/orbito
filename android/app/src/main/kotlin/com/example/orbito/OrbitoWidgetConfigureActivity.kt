package com.example.orbito

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Bundle
import android.view.Gravity
import android.widget.LinearLayout
import android.widget.TextView
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject

/**
 * Shared per-instance widget configuration activity for Habits, Priorities (DayPart filter),
 * Second Brain Note (pin specific note), and all 7 Progress Trackers (#1 Surface/Window/Goal).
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
            return
        }

        val progressKind = resolveProgressKind(providerClassName)
        if (progressKind != null) {
            configureProgressWidget(titleView, subtitleView, container, awm, data, progressKind)
            return
        }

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

    private fun resolveProgressKind(name: String): ProgressWidgetKind? {
        return when {
            name.contains("MomentumWidget") -> ProgressWidgetKind.MOMENTUM
            name.contains("RadarWidget") -> ProgressWidgetKind.RADAR
            name.contains("GoalBurnupWidget") -> ProgressWidgetKind.GOAL
            name.contains("WorkloadWidget") -> ProgressWidgetKind.WORKLOAD
            name.contains("DayFlowWidget") -> ProgressWidgetKind.DAYFLOW
            name.contains("OrbitRingsWidget") -> ProgressWidgetKind.RINGS
            name.contains("ProgressHubWidget") -> ProgressWidgetKind.HUB
            else -> null
        }
    }

    private fun configureProgressWidget(
        titleView: TextView,
        subtitleView: TextView,
        container: LinearLayout,
        awm: AppWidgetManager,
        data: SharedPreferences,
        kind: ProgressWidgetKind
    ) {
        var chosenSurface = "spatial"
        var chosenWindow = "30"
        var chosenGoalId = ""

        fun applyAndFinish() {
            data.edit()
                .putString("prog_surface_$appWidgetId", chosenSurface)
                .putString("prog_window_$appWidgetId", chosenWindow)
                .putString("prog_goal_id_$appWidgetId", chosenGoalId)
                .commit()
            OrbitoProgressWidgetHelper.updateWidget(
                this,
                awm,
                intArrayOf(appWidgetId),
                data,
                kind
            )
            finishWithResult()
        }

        titleView.text = "CONFIGURE PROGRESS WIDGET"
        subtitleView.text = "Pick wallpaper style, range, or specific goal for this widget:"

        addOptionButton(container, "Spatial Dark Surface (Default)", primary = true) {
            chosenSurface = "spatial"
            applyAndFinish()
        }
        addOptionButton(container, "OLED True Black Surface") {
            chosenSurface = "oled"
            applyAndFinish()
        }
        addOptionButton(container, "Clean Light Wallpaper Surface") {
            chosenSurface = "light"
            applyAndFinish()
        }

        if (kind == ProgressWidgetKind.MOMENTUM) {
            addOptionButton(container, "7-Day Focus Window (7D)") {
                chosenWindow = "7"
                applyAndFinish()
            }
            addOptionButton(container, "30-Day Trend Window (30D)") {
                chosenWindow = "30"
                applyAndFinish()
            }
        }

        if (kind == ProgressWidgetKind.GOAL) {
            try {
                val rawGoal = OrbitoWidgetSafe.readString(data, "progress_goal_burnup_json", "")
                if (rawGoal.isNotBlank()) {
                    val obj = JSONObject(rawGoal)
                    val goalsArr = obj.optJSONArray("goals")
                    if (goalsArr != null) {
                        for (i in 0 until goalsArr.length()) {
                            val g = goalsArr.optJSONObject(i) ?: continue
                            val id = g.optString("id")
                            val gTitle = g.optString("title", "Goal")
                            val gActual = g.optInt("actual", 0)
                            addOptionButton(container, "Track Goal: $gTitle ($gActual%)") {
                                chosenGoalId = id
                                applyAndFinish()
                            }
                        }
                    }
                }
            } catch (_: Exception) {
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
