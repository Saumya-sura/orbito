package com.example.orbito

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import es.antonborri.home_widget.HomeWidgetBackgroundReceiver

/**
 * Shared PendingIntent factory for Orbito home-screen widgets.
 */
object OrbitoWidgetIntents {
    private const val LAUNCH_ACTION = "es.antonborri.home_widget.action.LAUNCH"
    private const val BACKGROUND_ACTION = "es.antonborri.home_widget.action.BACKGROUND"

    fun activity(context: Context, uriString: String): PendingIntent? {
        return try {
            val intent = Intent(context, MainActivity::class.java).apply {
                action = LAUNCH_ACTION
                data = Uri.parse(uriString)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            PendingIntent.getActivity(context, uriString.hashCode(), intent, flags)
        } catch (_: Throwable) {
            null
        }
    }

    fun popup(context: Context, activityClass: Class<*>, requestCodeSeed: Int): PendingIntent? {
        return try {
            val intent = Intent(context, activityClass).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            PendingIntent.getActivity(context, requestCodeSeed, intent, flags)
        } catch (_: Throwable) {
            null
        }
    }

    fun background(context: Context, uriString: String): PendingIntent? {
        return try {
            val intent = Intent(context, HomeWidgetBackgroundReceiver::class.java).apply {
                action = BACKGROUND_ACTION
                data = Uri.parse(uriString)
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            PendingIntent.getBroadcast(context, uriString.hashCode(), intent, flags)
        } catch (_: Throwable) {
            null
        }
    }

    /**
     * Explicit PendingIntent template for ListView RemoteViews fillInIntent (requires FLAG_MUTABLE on API 31+).
     */
    fun backgroundTemplate(context: Context, templateCode: Int): PendingIntent? {
        return try {
            val intent = Intent(context, HomeWidgetBackgroundReceiver::class.java).apply {
                action = BACKGROUND_ACTION
            }
            val mutability = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_MUTABLE
            } else {
                0
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or mutability
            PendingIntent.getBroadcast(context, templateCode, intent, flags)
        } catch (_: Throwable) {
            null
        }
    }
}
