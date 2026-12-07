package com.example.orbito

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.net.Uri
import android.os.Bundle
import android.view.Window
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import android.widget.TextView
import android.widget.Toast
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject

/**
 * Lightweight translucent popup activity launched directly from the home screen Quick Capture widget.
 * Queues natural-language tasks and triggers background processing without leaving the wallpaper.
 */
class WidgetQuickCaptureActivity : Activity() {
    private var selectedDayPart: String = ""
    private var isUrgent: Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        window.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
        setContentView(R.layout.activity_widget_quick_capture)

        val input = findViewById<EditText>(R.id.popup_capture_input)
        val closeBtn = findViewById<TextView>(R.id.popup_close_btn)
        val morningChip = findViewById<TextView>(R.id.chip_daypart_morning)
        val afternoonChip = findViewById<TextView>(R.id.chip_daypart_afternoon)
        val eveningChip = findViewById<TextView>(R.id.chip_daypart_evening)
        val urgentChip = findViewById<TextView>(R.id.chip_urgent_toggle)
        val jarvisBtn = findViewById<TextView>(R.id.popup_jarvis_btn)
        val saveBtn = findViewById<TextView>(R.id.popup_save_btn)

        fun updateChipStyles() {
            val chips = listOf(
                morningChip to "morning",
                afternoonChip to "afternoon",
                eveningChip to "evening"
            )
            for ((chip, key) in chips) {
                val active = selectedDayPart == key
                chip.setBackgroundResource(
                    if (active) R.drawable.widget_btn_primary else R.drawable.widget_btn_soft_light
                )
                chip.setTextColor(if (active) Color.WHITE else Color.parseColor("#1C1F1D"))
            }
            urgentChip.setBackgroundResource(
                if (isUrgent) R.drawable.widget_btn_jarvis else R.drawable.widget_btn_soft_light
            )
        }

        morningChip.setOnClickListener {
            selectedDayPart = if (selectedDayPart == "morning") "" else "morning"
            updateChipStyles()
        }
        afternoonChip.setOnClickListener {
            selectedDayPart = if (selectedDayPart == "afternoon") "" else "afternoon"
            updateChipStyles()
        }
        eveningChip.setOnClickListener {
            selectedDayPart = if (selectedDayPart == "evening") "" else "evening"
            updateChipStyles()
        }
        urgentChip.setOnClickListener {
            isUrgent = !isUrgent
            updateChipStyles()
        }

        closeBtn.setOnClickListener { finish() }

        jarvisBtn.setOnClickListener {
            val launch = Intent(this, MainActivity::class.java).apply {
                action = "es.antonborri.home_widget.action.LAUNCH"
                data = Uri.parse("orbito://jarvis?listen=true")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            startActivity(launch)
            finish()
        }

        fun submitCapture() {
            val rawText = input.text.toString().trim()
            if (rawText.isEmpty()) {
                input.error = "Type a task or quick note"
                return
            }

            try {
                val prefs = HomeWidgetPlugin.getData(this)
                val existingRaw = prefs.getString("pending_quick_captures", "[]") ?: "[]"
                val queue = try {
                    JSONArray(existingRaw)
                } catch (_: Exception) {
                    JSONArray()
                }
                val entry = JSONObject().apply {
                    put("text", rawText)
                    put("dayPart", selectedDayPart)
                    put("urgent", isUrgent)
                    put("createdAt", System.currentTimeMillis())
                }
                queue.put(entry)
                prefs.edit().putString("pending_quick_captures", queue.toString()).commit()
                OrbitoWidgetIntents.background(this, "orbito://bg/process_captures").send()
                Toast.makeText(this, "Saved to Orbito", Toast.LENGTH_SHORT).show()
            } catch (_: Exception) {
                Toast.makeText(this, "Could not queue capture", Toast.LENGTH_SHORT).show()
            }
            finish()
        }

        saveBtn.setOnClickListener { submitCapture() }
        input.setOnEditorActionListener { _, actionId, _ ->
            if (actionId == EditorInfo.IME_ACTION_DONE) {
                submitCapture()
                true
            } else {
                false
            }
        }
        input.requestFocus()
    }
}
