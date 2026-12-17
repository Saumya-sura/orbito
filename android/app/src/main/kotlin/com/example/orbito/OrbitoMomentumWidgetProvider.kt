package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import es.antonborri.home_widget.HomeWidgetProvider

class OrbitoMomentumWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        OrbitoProgressWidgetHelper.updateWidget(
            context,
            appWidgetManager,
            appWidgetIds,
            widgetData,
            ProgressWidgetKind.MOMENTUM
        )
    }
}
