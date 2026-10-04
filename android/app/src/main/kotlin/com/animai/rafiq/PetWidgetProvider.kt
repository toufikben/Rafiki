package com.animai.rafiq

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File

/// Home-screen widget: the pet's picture (rendered by Flutter to a PNG), its
/// name and mood, a food gauge, and a button that opens the app to feed it.
class PetWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.pet_widget)

            views.setTextViewText(R.id.pet_name, widgetData.getString("pet_name", "AnimAi"))
            views.setTextViewText(R.id.pet_status, widgetData.getString("pet_status", ""))
            views.setProgressBar(R.id.pet_food, 100, widgetData.getInt("pet_food", 0), false)
            views.setTextViewText(
                R.id.feed_button,
                widgetData.getString("feed_label", context.getString(R.string.widget_feed)),
            )

            val imagePath = widgetData.getString("pet_image", null)
            val bitmap = imagePath?.let { path ->
                if (File(path).exists()) BitmapFactory.decodeFile(path) else null
            }
            if (bitmap != null) {
                views.setImageViewBitmap(R.id.pet_image, bitmap)
                views.setViewVisibility(R.id.pet_image, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.pet_image, View.INVISIBLE)
            }

            // Tapping the widget opens the app; the button opens it to feed.
            views.setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
            )
            views.setOnClickPendingIntent(
                R.id.feed_button,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("rafiq://feed"),
                ),
            )
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
