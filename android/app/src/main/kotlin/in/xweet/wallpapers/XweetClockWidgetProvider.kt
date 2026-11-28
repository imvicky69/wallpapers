package `in`.xweet.wallpapers

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Native Android Apple-style live clock AppWidgetProvider.
 * Uses Android's native [android.widget.TextClock] so minutes and dates tick
 * automatically in the launcher with zero background polling, while supporting
 * zoomed-in pure clock sizing when labels/date are hidden.
 */
class XweetClockWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val KEY_LAYOUT_STYLE = "clock_layout_style"
        const val KEY_THEME_ID = "clock_theme_id"
        const val KEY_ACCENT_HEX = "clock_accent_hex"
        const val KEY_USE_24H = "clock_use_24h"
        const val KEY_SHOW_DATE = "clock_show_date"
        const val KEY_PILL_LABEL = "clock_pill_label"
        const val KEY_WALLPAPER_PATH = "clock_wallpaper_path"

        private const val MAX_BG_WIDTH = 600
        private const val MAX_BG_HEIGHT = 600
        private const val BG_CORNER_RADIUS_DP = 26f
    }

    private data class ClockThemePalette(
        val backgroundRes: Int,
        val primaryColor: Int,
        val secondaryColor: Int,
        val defaultAccentColor: Int,
        val isWallpaperBackdrop: Boolean = false,
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            val options = appWidgetManager.getAppWidgetOptions(widgetId)
            val views = buildRemoteViews(context, widgetData, options)
            appWidgetManager.updateAppWidget(widgetId, views)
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

    private fun buildRemoteViews(
        context: Context,
        widgetData: SharedPreferences,
        options: Bundle?,
    ): RemoteViews {
        val layoutStyle = widgetData.getString(KEY_LAYOUT_STYLE, "classic") ?: "classic"
        val themeId = widgetData.getString(KEY_THEME_ID, "ios_dark") ?: "ios_dark"
        val customAccentHex = widgetData.getString(KEY_ACCENT_HEX, null)
        val use24h = (widgetData.all[KEY_USE_24H] as? Boolean) ?: false
        val showDate = (widgetData.all[KEY_SHOW_DATE] as? Boolean) ?: true
        val pillLabel = widgetData.getString(KEY_PILL_LABEL, "XWEET")?.trim() ?: "XWEET"

        val hasPill = pillLabel.isNotEmpty()
        val isMinimalTextOff = !hasPill && !showDate
        val minWidthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 150) ?: 150
        val minHeightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 150) ?: 150
        val sizeBoostSp = if (minWidthDp >= 200 && minHeightDp >= 180) 8f else 0f

        val palette = resolveTheme(themeId)
        val accentColor = parseHexOrNull(customAccentHex) ?: palette.defaultAccentColor

        val layoutRes = when (layoutStyle) {
            "stacked" -> R.layout.xweet_clock_widget_stacked
            "editorial" -> R.layout.xweet_clock_widget_editorial
            else -> R.layout.xweet_clock_widget_classic
        }

        return RemoteViews(context.packageName, layoutRes).apply {
            setInt(R.id.clock_root, "setBackgroundResource", palette.backgroundRes)

            // Tighter container padding when text is off so digits zoom edge-to-edge
            val padDp = if (isMinimalTextOff) 8f else 13f
            val padPx = WidgetBitmapUtils.dpToPx(context, padDp).toInt()
            setViewPadding(R.id.clock_content_container, padPx, padPx, padPx, padPx)

            // Optional Wallpaper Glass backdrop
            val bgPath = widgetData.getString(KEY_WALLPAPER_PATH, null)
                ?: widgetData.getString(XweetWallpaperWidgetProvider.KEY_IMAGE_PATH, null)
            val bgBitmap = if (palette.isWallpaperBackdrop) {
                WidgetBitmapUtils.decodeSampledRoundedBitmap(
                    filePath = bgPath,
                    reqWidth = MAX_BG_WIDTH,
                    reqHeight = MAX_BG_HEIGHT,
                    cornerRadiusPx = WidgetBitmapUtils.dpToPx(context, BG_CORNER_RADIUS_DP),
                )
            } else {
                null
            }

            if (bgBitmap != null) {
                setImageViewBitmap(R.id.clock_wallpaper_bg, bgBitmap)
                setViewVisibility(R.id.clock_wallpaper_bg, View.VISIBLE)
                setViewVisibility(R.id.clock_wallpaper_scrim, View.VISIBLE)
            } else {
                setViewVisibility(R.id.clock_wallpaper_bg, View.GONE)
                setViewVisibility(
                    R.id.clock_wallpaper_scrim,
                    if (palette.isWallpaperBackdrop) View.VISIBLE else View.GONE,
                )
            }

            // Pill Label
            if (hasPill) {
                setTextViewText(R.id.clock_pill_label, pillLabel.uppercase())
                setTextColor(R.id.clock_pill_label, accentColor)
                setViewVisibility(R.id.clock_pill_label, View.VISIBLE)
            } else {
                setViewVisibility(R.id.clock_pill_label, View.GONE)
            }

            // Date TextClock
            setViewVisibility(R.id.clock_date, if (showDate) View.VISIBLE else View.GONE)
            setTextColor(R.id.clock_date, palette.secondaryColor)
            val dateFormat = when (layoutStyle) {
                "stacked" -> "EEE d"
                "editorial" -> "EEEE, MMM d"
                else -> "EEE, MMM d"
            }
            setCharSequence(R.id.clock_date, "setFormat12Hour", dateFormat)
            setCharSequence(R.id.clock_date, "setFormat24Hour", dateFormat)

            when (layoutStyle) {
                "stacked" -> {
                    setViewVisibility(
                        R.id.clock_header_row,
                        if (!hasPill && !showDate) View.GONE else View.VISIBLE,
                    )
                    if (showDate) {
                        setInt(
                            R.id.clock_date,
                            "setGravity",
                            if (hasPill) Gravity.END else Gravity.CENTER_HORIZONTAL,
                        )
                    }

                    val hourFormat = if (use24h) "HH" else "hh"
                    setCharSequence(R.id.clock_hours, "setFormat12Hour", hourFormat)
                    setCharSequence(R.id.clock_hours, "setFormat24Hour", hourFormat)
                    setTextColor(R.id.clock_hours, palette.primaryColor)

                    setCharSequence(R.id.clock_minutes, "setFormat12Hour", "mm")
                    setCharSequence(R.id.clock_minutes, "setFormat24Hour", "mm")
                    setTextColor(R.id.clock_minutes, accentColor)

                    val stackedSizeSp = when {
                        isMinimalTextOff -> 76f + sizeBoostSp
                        !hasPill || !showDate -> 66f + sizeBoostSp
                        else -> 58f + sizeBoostSp
                    }
                    setTextViewTextSize(R.id.clock_hours, TypedValue.COMPLEX_UNIT_SP, stackedSizeSp)
                    setTextViewTextSize(R.id.clock_minutes, TypedValue.COMPLEX_UNIT_SP, stackedSizeSp)
                }

                "editorial" -> {
                    val showAmPm = !use24h
                    setViewVisibility(
                        R.id.clock_footer_row,
                        if (!hasPill && !showAmPm) View.GONE else View.VISIBLE,
                    )
                    if (showAmPm) {
                        setViewVisibility(R.id.clock_ampm, View.VISIBLE)
                        setCharSequence(R.id.clock_ampm, "setFormat12Hour", "a")
                        setCharSequence(R.id.clock_ampm, "setFormat24Hour", "a")
                        setTextColor(R.id.clock_ampm, palette.secondaryColor)
                    } else {
                        setViewVisibility(R.id.clock_ampm, View.GONE)
                    }

                    val timeFormat = if (use24h) "HH:mm" else "h:mm"
                    setCharSequence(R.id.clock_time, "setFormat12Hour", timeFormat)
                    setCharSequence(R.id.clock_time, "setFormat24Hour", timeFormat)
                    setTextColor(R.id.clock_time, palette.primaryColor)

                    val editorialSizeSp = when {
                        isMinimalTextOff && use24h -> 56f + sizeBoostSp
                        isMinimalTextOff -> 52f + sizeBoostSp
                        !hasPill || !showDate -> 50f + sizeBoostSp
                        else -> 46f + sizeBoostSp
                    }
                    setTextViewTextSize(R.id.clock_time, TypedValue.COMPLEX_UNIT_SP, editorialSizeSp)
                }

                else -> {
                    val showAmPm = !use24h
                    setViewVisibility(
                        R.id.clock_header_row,
                        if (!hasPill && !showAmPm) View.GONE else View.VISIBLE,
                    )
                    if (showAmPm) {
                        setViewVisibility(R.id.clock_ampm, View.VISIBLE)
                        setCharSequence(R.id.clock_ampm, "setFormat12Hour", "a")
                        setCharSequence(R.id.clock_ampm, "setFormat24Hour", "a")
                        setTextColor(R.id.clock_ampm, palette.secondaryColor)
                    } else {
                        setViewVisibility(R.id.clock_ampm, View.GONE)
                    }

                    val timeFormat = if (use24h) "HH:mm" else "h:mm"
                    setCharSequence(R.id.clock_time, "setFormat12Hour", timeFormat)
                    setCharSequence(R.id.clock_time, "setFormat24Hour", timeFormat)
                    setTextColor(R.id.clock_time, palette.primaryColor)

                    setInt(
                        R.id.clock_time,
                        "setGravity",
                        if (isMinimalTextOff) Gravity.CENTER_HORIZONTAL else Gravity.START,
                    )

                    val classicSizeSp = when {
                        isMinimalTextOff && use24h -> 58f + sizeBoostSp
                        isMinimalTextOff -> 54f + sizeBoostSp
                        !hasPill || !showDate -> 52f + sizeBoostSp
                        else -> 48f + sizeBoostSp
                    }
                    setTextViewTextSize(R.id.clock_time, TypedValue.COMPLEX_UNIT_SP, classicSizeSp)
                }
            }

            // Tap anywhere on the clock widget to open Clock Widget Studio
            val studioIntent = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse("xweet://clock/studio"),
            )
            setOnClickPendingIntent(R.id.clock_root, studioIntent)
        }
    }

    private fun resolveTheme(themeId: String): ClockThemePalette {
        return when (themeId) {
            "ios_light" -> ClockThemePalette(
                backgroundRes = R.drawable.clock_bg_ios_light,
                primaryColor = Color.parseColor("#111111"),
                secondaryColor = Color.parseColor("#6B6B70"),
                defaultAccentColor = Color.parseColor("#007AFF"),
            )
            "standby_coral" -> ClockThemePalette(
                backgroundRes = R.drawable.clock_bg_standby_coral,
                primaryColor = Color.parseColor("#FF453A"),
                secondaryColor = Color.parseColor("#CCFF453A"),
                defaultAccentColor = Color.parseColor("#FF453A"),
            )
            "xweet_paper" -> ClockThemePalette(
                backgroundRes = R.drawable.clock_bg_xweet_paper,
                primaryColor = Color.parseColor("#171815"),
                secondaryColor = Color.parseColor("#858779"),
                defaultAccentColor = Color.parseColor("#171815"),
            )
            "xweet_carbon" -> ClockThemePalette(
                backgroundRes = R.drawable.clock_bg_xweet_carbon,
                primaryColor = Color.parseColor("#D7F36A"),
                secondaryColor = Color.parseColor("#B7A7D9"),
                defaultAccentColor = Color.parseColor("#D7F36A"),
            )
            "wallpaper_glass" -> ClockThemePalette(
                backgroundRes = R.drawable.clock_bg_ios_dark,
                primaryColor = Color.parseColor("#FFFFFF"),
                secondaryColor = Color.parseColor("#E5E5EA"),
                defaultAccentColor = Color.parseColor("#D7F36A"),
                isWallpaperBackdrop = true,
            )
            else -> ClockThemePalette(
                backgroundRes = R.drawable.clock_bg_ios_dark,
                primaryColor = Color.parseColor("#FFFFFF"),
                secondaryColor = Color.parseColor("#A1A1A6"),
                defaultAccentColor = Color.parseColor("#FF9F0A"),
            )
        }
    }

    private fun parseHexOrNull(hex: String?): Int? {
        if (hex.isNullOrBlank()) return null
        return try {
            Color.parseColor(hex.trim())
        } catch (_: IllegalArgumentException) {
            null
        }
    }
}
