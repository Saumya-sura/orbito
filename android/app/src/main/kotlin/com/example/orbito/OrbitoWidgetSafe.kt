package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.util.Log

/**
 * Type-safe SharedPreferences reader and exception boundary for all AppWidgetProviders.
 * Prevents stale preference types (ClassCastException) or launcher IPC errors from
 * crashing the main Orbito process at startup or during widget pinning.
 */
object OrbitoWidgetSafe {
    const val TAG = "OrbitoWidgets"

    fun readString(prefs: SharedPreferences, key: String, defaultValue: String): String {
        return try {
            val raw = prefs.all[key] ?: return defaultValue
            when (raw) {
                is String -> raw
                else -> raw.toString()
            }
        } catch (_: Throwable) {
            defaultValue
        }
    }

    fun readInt(prefs: SharedPreferences, key: String, defaultValue: Int): Int {
        return try {
            val raw = prefs.all[key] ?: return defaultValue
            when (raw) {
                is Int -> raw
                is Number -> raw.toInt()
                is String -> raw.toIntOrNull() ?: defaultValue
                else -> defaultValue
            }
        } catch (_: Throwable) {
            defaultValue
        }
    }

    fun readBoolean(prefs: SharedPreferences, key: String, defaultValue: Boolean): Boolean {
        return try {
            val raw = prefs.all[key] ?: return defaultValue
            when (raw) {
                is Boolean -> raw
                is String -> raw.equals("true", ignoreCase = true)
                is Number -> raw.toInt() != 0
                else -> defaultValue
            }
        } catch (_: Throwable) {
            defaultValue
        }
    }

    inline fun runGuarded(providerName: String, block: () -> Unit) {
        try {
            block()
        } catch (t: Throwable) {
            Log.e(TAG, "Guarded widget failure in $providerName", t)
        }
    }

    inline fun updateIdsSafely(
        providerName: String,
        appWidgetIds: IntArray,
        perWidget: (Int) -> Unit
    ) {
        for (appWidgetId in appWidgetIds) {
            if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) continue
            try {
                perWidget(appWidgetId)
            } catch (t: Throwable) {
                Log.e(TAG, "Failed updating $providerName widgetId=$appWidgetId", t)
            }
        }
    }

    @Suppress("UNUSED_PARAMETER")
    fun noop(context: Context) {}
}
