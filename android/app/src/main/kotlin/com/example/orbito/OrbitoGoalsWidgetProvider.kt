package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoGoalsWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val activeCount = OrbitoWidgetSafe.readString(widgetData, "goals_active_text", "0 Active Trajectory")
        val goal1Title = OrbitoWidgetSafe.readString(widgetData, "goal_1_title", "No active goal")
        val goal1Progress = OrbitoWidgetSafe.readString(widgetData, "goal_1_progress", "0%")
        val goal1Milestone = OrbitoWidgetSafe.readString(widgetData, "goal_1_milestone", "Tap to set a weekly goal")
        val goal2Title = OrbitoWidgetSafe.readString(widgetData, "goal_2_title", "")
        val goal2Progress = OrbitoWidgetSafe.readString(widgetData, "goal_2_progress", "")
        val goal2Milestone = OrbitoWidgetSafe.readString(widgetData, "goal_2_milestone", "")

        OrbitoWidgetSafe.updateIdsSafely("Goals", appWidgetIds) { appWidgetId ->
            val views = RemoteViews(context.packageName, R.layout.orbito_goals_widget).apply {
                setTextViewText(R.id.widget_goals_active_count, activeCount)
                setTextViewText(R.id.widget_goal_1_title, goal1Title)
                setTextViewText(R.id.widget_goal_1_progress, goal1Progress)
                setTextViewText(R.id.widget_goal_1_milestone, goal1Milestone)
                setTextViewText(R.id.widget_goal_2_title, goal2Title)
                setTextViewText(R.id.widget_goal_2_progress, goal2Progress)
                setTextViewText(R.id.widget_goal_2_milestone, goal2Milestone)

                OrbitoWidgetIntents.activity(context, "orbito://goals")
                    ?.let { setOnClickPendingIntent(R.id.widget_goals_container, it) }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
