package com.example.orbito

import android.content.Intent
import android.widget.RemoteViewsService

class OrbitoHabitListService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return OrbitoWidgetListFactory(applicationContext, intent, isHabit = true)
    }
}
