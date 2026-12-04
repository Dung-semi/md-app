package com.dungsemi.md

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File

/**
 * Home-screen widget (SPEC 10). The Dart side (lib/core/widget) decides what
 * to show and saves it with home_widget; this class only draws it.
 *
 * Keys: widget_mode (mine | nearby | empty | signedOut), widget_post_id,
 * widget_caption, widget_photo (absolute path of the downloaded image).
 */
class MdWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val mode = widgetData.getString("widget_mode", null) ?: "empty"
        val postId = widgetData.getString("widget_post_id", null)
        val caption = widgetData.getString("widget_caption", null)
        val path = widgetData.getString("widget_photo", null)

        val photo = if ((mode == "mine" || mode == "nearby") && postId != null) {
            loadBitmap(path)
        } else {
            null
        }

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.md_widget)
            if (photo != null) {
                views.setViewVisibility(R.id.widget_photo_group, View.VISIBLE)
                views.setViewVisibility(R.id.widget_message_group, View.GONE)
                views.setImageViewBitmap(R.id.widget_photo, photo)
                views.setTextViewText(R.id.widget_caption, caption ?: "")
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("mdapp://post/$postId"),
                    ),
                )
            } else {
                views.setViewVisibility(R.id.widget_photo_group, View.GONE)
                views.setViewVisibility(R.id.widget_message_group, View.VISIBLE)
                views.setTextViewText(
                    R.id.widget_message,
                    context.getString(
                        if (mode == "signedOut") R.string.widget_signed_out
                        else R.string.widget_empty
                    ),
                )
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    /** Decodes the saved image at most 720 px wide (RemoteViews size limit). */
    private fun loadBitmap(path: String?): Bitmap? {
        if (path == null) return null
        val file = File(path)
        if (!file.exists()) return null
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, bounds)
            var sample = 1
            while (bounds.outWidth / (sample * 2) >= MAX_PX) sample *= 2
            BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
        } catch (_: Throwable) {
            null
        }
    }

    private companion object {
        const val MAX_PX = 720
    }
}
