package com.example.rooznegar

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class CalendarHomeWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: android.content.SharedPreferences
    ) {
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.calendar_widget).apply {
                setTextViewText(R.id.widget_title, "تقویم")
                setTextViewText(R.id.widget_date, widgetData.getString("widget_date", "امروز") ?: "امروز")
                setTextViewText(R.id.widget_tasks, widgetData.getString("widget_tasks", "برای امروز کاری ثبت نشده است") ?: "برای امروز کاری ثبت نشده است")
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
