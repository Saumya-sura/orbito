package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoGoalsWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.orbito_goals_widget).apply {
                val activeCount = widgetData.getString("goals_active_text", "0 Active Trajectory")
                val goal1Title = widgetData.getString("goal_1_title", "No active goal")
                val goal1Progress = widgetData.getString("goal_1_progress", "0%")
                val goal1Milestone = widgetData.getString("goal_1_milestone", "Tap to set a weekly goal")

                val goal2Title = widgetData.getString("goal_2_title", "")
                val goal2Progress = widgetData.getString("goal_2_progress", "")
                val goal2Milestone = widgetData.getString("goal_2_milestone", "")

                setTextViewText(R.id.widget_goals_active_count, activeCount)
                setTextViewText(R.id.widget_goal_1_title, goal1Title)
                setTextViewText(R.id.widget_goal_1_progress, goal1Progress)
                setTextViewText(R.id.widget_goal_1_milestone, goal1Milestone)

                setTextViewText(R.id.widget_goal_2_title, goal2Title)
                setTextViewText(R.id.widget_goal_2_progress, goal2Progress)
                setTextViewText(R.id.widget_goal_2_milestone, goal2Milestone)

                val openGoalsIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("orbito://goals")
                )
                setOnClickPendingIntent(R.id.widget_goals_container, openGoalsIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
