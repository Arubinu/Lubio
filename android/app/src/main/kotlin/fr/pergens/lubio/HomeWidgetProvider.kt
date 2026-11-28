// SPDX-License-Identifier: GPL-3.0-or-later
package fr.pergens.lubio

import android.app.KeyguardManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import fr.pergens.lubio.widget.LubioWidgetPlugin
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * Home screen widget: the next dose of today still to confirm, with a
 * "Taken ✓" button (same as the Quick Settings tile), or the next one of the
 * coming days. The app sends the doses of the next days with their texts
 * (lib/core/platform/home_widget.dart); the widget picks the line of the
 * current day, so it stays right after midnight without the app.
 */
class HomeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        render(context, manager, ids)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            LubioWidgetPlugin.ACTION_REFRESH -> refreshAll(context)
            ACTION_TAKE -> {
                // Widgets on the lock screen (some tablets): only once unlocked.
                val keyguard = context.getSystemService(KeyguardManager::class.java)
                if (keyguard?.isKeyguardLocked != true) QuickTileService.take(context.applicationContext)
            }
        }
    }

    companion object {
        private const val ACTION_TAKE = "fr.pergens.lubio.widget.TAKE"

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, HomeWidgetProvider::class.java))
            if (ids.isNotEmpty()) render(context, manager, ids)
        }

        private fun dayKey(offset: Int): String {
            val c = Calendar.getInstance()
            c.add(Calendar.DAY_OF_YEAR, offset)
            return SimpleDateFormat("yyyy-MM-dd", Locale.US).format(c.time)
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val views = RemoteViews(context.packageName, R.layout.home_widget)
            val raw = context.getSharedPreferences(LubioWidgetPlugin.PREFS, Context.MODE_PRIVATE)
                .getString(LubioWidgetPlugin.KEY, null)
            var title = context.getString(R.string.widget_label)
            var detail = if (raw == null) context.getString(R.string.widget_open_app) else ""
            var canTake = false
            if (raw != null) {
                try {
                    val data = JSONObject(raw)
                    val today = dayKey(0)
                    val tomorrow = dayKey(1)
                    val slots = data.getJSONArray("slots")
                    var slot: JSONObject? = null
                    for (i in 0 until slots.length()) {
                        val s = slots.getJSONObject(i)
                        if (s.getString("day") >= today) {
                            slot = s
                            break
                        }
                    }
                    views.setTextViewText(R.id.widget_take, data.optString("taken", context.getString(R.string.quick_tile_label)))
                    if (slot == null) {
                        title = data.optString("nothing", title)
                    } else {
                        val day = slot.getString("day")
                        val time = slot.getString("time")
                        canTake = day == today
                        title = slot.getString("title")
                        val moment = when (day) {
                            today -> time
                            tomorrow -> data.optString("tomorrow") + " · " + time
                            else -> weekday(day, data.optString("lang")) + " · " + time
                        }
                        detail = moment + " · " + slot.optString("stock")
                    }
                } catch (e: Exception) {
                    // Unreadable data: the default texts stay.
                }
            }
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_detail, detail)
            views.setViewVisibility(R.id.widget_detail, if (detail.isEmpty()) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.widget_take, if (canTake) View.VISIBLE else View.GONE)
            val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            views.setOnClickPendingIntent(
                R.id.widget_take,
                PendingIntent.getBroadcast(
                    context,
                    0,
                    Intent(context, HomeWidgetProvider::class.java).setAction(ACTION_TAKE),
                    flags,
                ),
            )
            // The rest of the widget opens the app (whatever its icon).
            context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
                views.setOnClickPendingIntent(R.id.widget_root, PendingIntent.getActivity(context, 1, it, flags))
            }
            manager.updateAppWidget(ids, views)
        }

        /** "Mon 30", in the language of the app. */
        private fun weekday(day: String, lang: String): String = try {
            val locale = if (lang.isEmpty()) Locale.getDefault() else Locale.forLanguageTag(lang.replace('_', '-'))
            val date = SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(day)!!
            val pattern = android.text.format.DateFormat.getBestDateTimePattern(locale, "EEEd")
            SimpleDateFormat(pattern, locale).format(date)
        } catch (e: Exception) {
            day
        }

        /** Android 8+: the launcher offers to place the widget. */
        fun requestPin(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
            val manager = AppWidgetManager.getInstance(context)
            if (!manager.isRequestPinAppWidgetSupported) return false
            return manager.requestPinAppWidget(ComponentName(context, HomeWidgetProvider::class.java), null, null)
        }
    }
}
