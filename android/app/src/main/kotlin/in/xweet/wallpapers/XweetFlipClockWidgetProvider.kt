package `in`.xweet.wallpapers

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar
import java.util.Locale

/**
 * Minimal full-width (4x2) Split-Flap Flip Clock widget that animates a vertical
 * card flip on every minute boundary while keeping digits synced via native [android.widget.TextClock].
 */
class XweetFlipClockWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val ACTION_MINUTE_FLIP = "in.xweet.wallpapers.ACTION_MINUTE_FLIP"
        const val KEY_FLIP_THEME_ID = "flip_clock_theme_id"
        const val KEY_FLIP_USE_24H = "flip_clock_use_24h"
        const val KEY_FLIP_SHOW_DATE = "flip_clock_show_date"
        private const val KEY_MIN_ACTIVE_CHILD = "flip_min_active_child"
        private const val KEY_HOUR_ACTIVE_CHILD = "flip_hour_active_child"
        private const val ALARM_REQUEST_CODE = 4401
    }

    private data class FlipPalette(
        val containerRes: Int,
        val tileRes: Int,
        val hourColor: Int,
        val minuteColor: Int,
        val secondaryColor: Int,
        val hingeColor: Int,
    )

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_MINUTE_FLIP -> {
                triggerMinuteFlip(context)
                return
            }
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            -> {
                val manager = AppWidgetManager.getInstance(context)
                val ids = getActiveWidgetIds(context, manager)
                if (ids.isNotEmpty()) {
                    onUpdate(context, manager, ids, HomeWidgetPlugin.getData(context))
                    scheduleNextMinuteFlip(context)
                }
                return
            }
        }
        super.onReceive(context, intent)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        scheduleNextMinuteFlip(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        cancelMinuteFlip(context)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        widgetData.edit()
            .putInt(KEY_MIN_ACTIVE_CHILD, 0)
            .putInt(KEY_HOUR_ACTIVE_CHILD, 0)
            .apply()

        appWidgetIds.forEach { widgetId ->
            val options = appWidgetManager.getAppWidgetOptions(widgetId)
            val views = buildRemoteViews(context, widgetData, options)
            appWidgetManager.updateAppWidget(widgetId, views)
        }
        if (appWidgetIds.isNotEmpty()) {
            scheduleNextMinuteFlip(context)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val widgetData = HomeWidgetPlugin.getData(context)
        val views = buildRemoteViews(context, widgetData, newOptions)
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    private fun triggerMinuteFlip(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = getActiveWidgetIds(context, manager)
        if (ids.isEmpty()) {
            cancelMinuteFlip(context)
            return
        }

        val prefs = HomeWidgetPlugin.getData(context)
        val use24h = (prefs.all[KEY_FLIP_USE_24H] as? Boolean) ?: false
        val cal = Calendar.getInstance()
        val prevCal = (cal.clone() as Calendar).apply { add(Calendar.MINUTE, -1) }
        val prevMinStr = String.format(Locale.US, "%02d", prevCal.get(Calendar.MINUTE))

        val curMinChild = prefs.getInt(KEY_MIN_ACTIVE_CHILD, 0)
        val nextMinChild = (curMinChild + 1) % 2

        val partial = RemoteViews(context.packageName, R.layout.xweet_flip_clock_widget)

        // Freeze outgoing minute card on the previous minute so the flip visibly turns
        if (curMinChild == 0) {
            partial.setTextViewText(R.id.flip_min_old_a, prevMinStr)
            partial.setViewVisibility(R.id.flip_min_old_a, View.VISIBLE)
            partial.setViewVisibility(R.id.flip_min_text_a, View.GONE)

            partial.setViewVisibility(R.id.flip_min_old_b, View.GONE)
            partial.setViewVisibility(R.id.flip_min_text_b, View.VISIBLE)
        } else {
            partial.setTextViewText(R.id.flip_min_old_b, prevMinStr)
            partial.setViewVisibility(R.id.flip_min_old_b, View.VISIBLE)
            partial.setViewVisibility(R.id.flip_min_text_b, View.GONE)

            partial.setViewVisibility(R.id.flip_min_old_a, View.GONE)
            partial.setViewVisibility(R.id.flip_min_text_a, View.VISIBLE)
        }
        partial.showNext(R.id.flip_min_flipper)

        var nextHourChild = prefs.getInt(KEY_HOUR_ACTIVE_CHILD, 0)
        if (cal.get(Calendar.MINUTE) == 0) {
            val prevHourVal = if (use24h) {
                prevCal.get(Calendar.HOUR_OF_DAY)
            } else {
                val h = prevCal.get(Calendar.HOUR)
                if (h == 0) 12 else h
            }
            val prevHourStr = String.format(Locale.US, "%02d", prevHourVal)

            if (nextHourChild == 0) {
                partial.setTextViewText(R.id.flip_hour_old_a, prevHourStr)
                partial.setViewVisibility(R.id.flip_hour_old_a, View.VISIBLE)
                partial.setViewVisibility(R.id.flip_hour_text_a, View.GONE)

                partial.setViewVisibility(R.id.flip_hour_old_b, View.GONE)
                partial.setViewVisibility(R.id.flip_hour_text_b, View.VISIBLE)
            } else {
                partial.setTextViewText(R.id.flip_hour_old_b, prevHourStr)
                partial.setViewVisibility(R.id.flip_hour_old_b, View.VISIBLE)
                partial.setViewVisibility(R.id.flip_hour_text_b, View.GONE)

                partial.setViewVisibility(R.id.flip_hour_old_a, View.GONE)
                partial.setViewVisibility(R.id.flip_hour_text_a, View.VISIBLE)
            }
            partial.showNext(R.id.flip_hour_flipper)
            nextHourChild = (nextHourChild + 1) % 2
        }

        prefs.edit()
            .putInt(KEY_MIN_ACTIVE_CHILD, nextMinChild)
            .putInt(KEY_HOUR_ACTIVE_CHILD, nextHourChild)
            .apply()

        manager.partiallyUpdateAppWidget(ids, partial)
        scheduleNextMinuteFlip(context)
    }

    private fun buildRemoteViews(
        context: Context,
        widgetData: SharedPreferences,
        options: Bundle?,
    ): RemoteViews {
        val themeId = widgetData.getString(KEY_FLIP_THEME_ID, "carbon_matte") ?: "carbon_matte"
        val use24h = (widgetData.all[KEY_FLIP_USE_24H] as? Boolean) ?: false
        val showDate = (widgetData.all[KEY_FLIP_SHOW_DATE] as? Boolean) ?: false
        val palette = resolvePalette(themeId)

        val minWidthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 150) ?: 150
        val minHeightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 140) ?: 140
        val tileWidthDp = ((minWidthDp - 20f) / 2f).coerceAtLeast(44f)
        val tileHeightDp = (minHeightDp - if (showDate) 32f else 14f).coerceAtLeast(44f)
        val maxWidthSp = (tileWidthDp * 0.80f) / 1.12f
        val maxHeightSp = tileHeightDp * 0.56f
        val digitSp = minOf(maxWidthSp, maxHeightSp).coerceIn(34f, 80f)

        val hourFormat = if (use24h) "HH" else "hh"

        return RemoteViews(context.packageName, R.layout.xweet_flip_clock_widget).apply {
            setInt(R.id.flip_root, "setBackgroundResource", palette.containerRes)
            setDisplayedChild(R.id.flip_hour_flipper, 0)
            setDisplayedChild(R.id.flip_min_flipper, 0)

            // Date strip
            setViewVisibility(R.id.flip_date_row, if (showDate) View.VISIBLE else View.GONE)
            setTextColor(R.id.flip_date, palette.secondaryColor)

            // Hour cards (A & B)
            listOf(R.id.flip_hour_card_a, R.id.flip_hour_card_b).forEach { id ->
                setInt(id, "setBackgroundResource", palette.tileRes)
            }
            listOf(R.id.flip_hour_text_a, R.id.flip_hour_text_b).forEach { id ->
                setViewVisibility(id, View.VISIBLE)
                setCharSequence(id, "setFormat12Hour", hourFormat)
                setCharSequence(id, "setFormat24Hour", hourFormat)
                setTextColor(id, palette.hourColor)
                setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, digitSp)
            }
            listOf(R.id.flip_hour_old_a, R.id.flip_hour_old_b).forEach { id ->
                setViewVisibility(id, View.GONE)
                setTextColor(id, palette.hourColor)
                setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, digitSp)
            }
            listOf(R.id.flip_ampm_a, R.id.flip_ampm_b).forEach { id ->
                setViewVisibility(id, if (use24h) View.GONE else View.VISIBLE)
                setTextColor(id, palette.secondaryColor)
            }
            listOf(R.id.flip_hour_hinge_a, R.id.flip_hour_hinge_b).forEach { id ->
                setInt(id, "setBackgroundColor", palette.hingeColor)
            }

            // Minute cards (A & B)
            listOf(R.id.flip_min_card_a, R.id.flip_min_card_b).forEach { id ->
                setInt(id, "setBackgroundResource", palette.tileRes)
            }
            listOf(R.id.flip_min_text_a, R.id.flip_min_text_b).forEach { id ->
                setViewVisibility(id, View.VISIBLE)
                setTextColor(id, palette.minuteColor)
                setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, digitSp)
            }
            listOf(R.id.flip_min_old_a, R.id.flip_min_old_b).forEach { id ->
                setViewVisibility(id, View.GONE)
                setTextColor(id, palette.minuteColor)
                setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, digitSp)
            }
            listOf(R.id.flip_min_hinge_a, R.id.flip_min_hinge_b).forEach { id ->
                setInt(id, "setBackgroundColor", palette.hingeColor)
            }

            // Tap anywhere to open Clock Studio on the Flip Clock tab
            val studioIntent = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse("xweet://clock/flip"),
            )
            setOnClickPendingIntent(R.id.flip_root, studioIntent)
        }
    }

    private fun resolvePalette(themeId: String): FlipPalette {
        return when (themeId) {
            "paper_minimal" -> FlipPalette(
                containerRes = R.drawable.flip_widget_container_light,
                tileRes = R.drawable.flip_tile_light,
                hourColor = Color.parseColor("#171815"),
                minuteColor = Color.parseColor("#171815"),
                secondaryColor = Color.parseColor("#858779"),
                hingeColor = Color.parseColor("#30171815"),
            )
            "obsidian_lime" -> FlipPalette(
                containerRes = R.drawable.flip_widget_container_dark,
                tileRes = R.drawable.flip_tile_obsidian,
                hourColor = Color.parseColor("#F0EFE6"),
                minuteColor = Color.parseColor("#D7F36A"),
                secondaryColor = Color.parseColor("#A1A396"),
                hingeColor = Color.parseColor("#DD090A08"),
            )
            "standby_red" -> FlipPalette(
                containerRes = R.drawable.clock_bg_standby_coral,
                tileRes = R.drawable.flip_tile_dark,
                hourColor = Color.parseColor("#FF453A"),
                minuteColor = Color.parseColor("#FF453A"),
                secondaryColor = Color.parseColor("#BBFF453A"),
                hingeColor = Color.parseColor("#DD000000"),
            )
            else -> FlipPalette(
                containerRes = R.drawable.flip_widget_container_dark,
                tileRes = R.drawable.flip_tile_dark,
                hourColor = Color.parseColor("#F0EFE6"),
                minuteColor = Color.parseColor("#F0EFE6"),
                secondaryColor = Color.parseColor("#8E9088"),
                hingeColor = Color.parseColor("#CC090A08"),
            )
        }
    }

    private fun getActiveWidgetIds(
        context: Context,
        manager: AppWidgetManager,
    ): IntArray {
        return manager.getAppWidgetIds(
            ComponentName(context, XweetFlipClockWidgetProvider::class.java),
        )
    }

    private fun buildFlipPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, XweetFlipClockWidgetProvider::class.java).apply {
            action = ACTION_MINUTE_FLIP
        }
        return PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun scheduleNextMinuteFlip(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val now = System.currentTimeMillis()
        val nextMinute = ((now / 60_000L) + 1L) * 60_000L
        val pi = buildFlipPendingIntent(context)

        try {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }
            if (canExact) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC, nextMinute, pi)
            } else {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC, nextMinute, pi)
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC, nextMinute, pi)
        }
    }

    private fun cancelMinuteFlip(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        alarmManager.cancel(buildFlipPendingIntent(context))
    }
}
