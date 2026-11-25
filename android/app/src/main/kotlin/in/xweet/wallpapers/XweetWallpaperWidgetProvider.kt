package `in`.xweet.wallpapers

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Native Android home-screen AppWidgetProvider for Xweet Wallpapers.
 * Renders the currently synced wallpaper card and wires tap-to-preview,
 * background "Next" cycling (via home_widget), and native "Apply" execution.
 */
class XweetWallpaperWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val ACTION_APPLY_WALLPAPER = "in.xweet.wallpapers.ACTION_APPLY_WIDGET_WALLPAPER"

        const val KEY_WALLPAPER_ID = "widget_wallpaper_id"
        const val KEY_WALLPAPER_TITLE = "widget_wallpaper_title"
        const val KEY_WALLPAPER_CATEGORY = "widget_wallpaper_category"
        const val KEY_IMAGE_PATH = "widget_image_path"
        const val KEY_FULL_PATH = "widget_full_path"
        const val KEY_PHONE_URL = "widget_phone_url"
        const val KEY_APPLY_TARGET = "widget_apply_target"

        private const val DEFAULT_APPLY_LABEL = "APPLY"
        private const val MAX_WIDGET_IMAGE_WIDTH = 600
        private const val MAX_WIDGET_IMAGE_HEIGHT = 1000
        private const val IMAGE_CORNER_RADIUS_DP = 16f

        private val applyExecutor = Executors.newSingleThreadExecutor()
        private val mainHandler = Handler(Looper.getMainLooper())

        fun refreshAllWidgets(context: Context, applyLabelOverride: String? = null) {
            val appWidgetManager = AppWidgetManager.getInstance(context.applicationContext)
            val component = ComponentName(context.applicationContext, XweetWallpaperWidgetProvider::class.java)
            val ids = appWidgetManager.getAppWidgetIds(component)
            if (ids.isEmpty()) return

            val widgetData = HomeWidgetPlugin.getData(context.applicationContext)
            ids.forEach { widgetId ->
                val views = buildRemoteViews(
                    context = context.applicationContext,
                    widgetData = widgetData,
                    applyLabelOverride = applyLabelOverride,
                )
                appWidgetManager.updateAppWidget(widgetId, views)
            }
        }

        private fun buildRemoteViews(
            context: Context,
            widgetData: SharedPreferences,
            applyLabelOverride: String? = null,
        ): RemoteViews {
            val wallpaperId = widgetData.getString(KEY_WALLPAPER_ID, null)?.trim().orEmpty()
            val title = widgetData.getString(KEY_WALLPAPER_TITLE, null)?.takeIf { it.isNotBlank() }
                ?: "Xweet Wallpapers"
            val category = widgetData.getString(KEY_WALLPAPER_CATEGORY, null)?.takeIf { it.isNotBlank() }
                ?: "CURATED"
            val imagePath = widgetData.getString(KEY_IMAGE_PATH, null)

            val bitmap = decodeSampledRoundedBitmap(
                filePath = imagePath,
                reqWidth = MAX_WIDGET_IMAGE_WIDTH,
                reqHeight = MAX_WIDGET_IMAGE_HEIGHT,
                cornerRadiusPx = dpToPx(context, IMAGE_CORNER_RADIUS_DP),
            )

            return RemoteViews(context.packageName, R.layout.xweet_wallpaper_widget).apply {
                setTextViewText(R.id.widget_title, title)
                setTextViewText(R.id.widget_category_badge, category.uppercase())
                setTextViewText(R.id.widget_btn_apply, applyLabelOverride ?: DEFAULT_APPLY_LABEL)

                if (bitmap != null) {
                    setImageViewBitmap(R.id.widget_wallpaper_image, bitmap)
                    setViewVisibility(R.id.widget_wallpaper_image, View.VISIBLE)
                    setViewVisibility(R.id.widget_empty_state, View.GONE)
                } else {
                    setViewVisibility(R.id.widget_wallpaper_image, View.GONE)
                    setViewVisibility(R.id.widget_empty_state, View.VISIBLE)
                }

                // 1. Tap preview image/card -> open app (deep-link to wallpaper preview if synced)
                val previewUri = if (wallpaperId.isNotEmpty()) {
                    Uri.parse("xweet://wallpaper/$wallpaperId")
                } else {
                    null
                }
                val launchIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    previewUri,
                )
                setOnClickPendingIntent(R.id.widget_preview_container, launchIntent)

                // 2. Tap NEXT -> invoke background Dart callback (or open app if not yet synced)
                val nextIntent = if (wallpaperId.isNotEmpty()) {
                    HomeWidgetBackgroundIntent.getBroadcast(
                        context,
                        Uri.parse("xweet://widget/next"),
                    )
                } else {
                    launchIntent
                }
                setOnClickPendingIntent(R.id.widget_btn_next, nextIntent)

                // 3. Tap APPLY -> apply wallpaper directly in background via WallpaperApplier
                val applyIntent = if (wallpaperId.isNotEmpty()) {
                    createApplyPendingIntent(context)
                } else {
                    launchIntent
                }
                setOnClickPendingIntent(R.id.widget_btn_apply, applyIntent)
            }
        }

        private fun createApplyPendingIntent(context: Context): PendingIntent {
            val intent = Intent(context.applicationContext, XweetWallpaperWidgetProvider::class.java).apply {
                action = ACTION_APPLY_WALLPAPER
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                flags = flags or PendingIntent.FLAG_IMMUTABLE
            }
            return PendingIntent.getBroadcast(context.applicationContext, 101, intent, flags)
        }

        private fun dpToPx(context: Context, dp: Float): Float {
            return dp * context.resources.displayMetrics.density
        }

        private fun decodeSampledRoundedBitmap(
            filePath: String?,
            reqWidth: Int,
            reqHeight: Int,
            cornerRadiusPx: Float,
        ): Bitmap? {
            if (filePath.isNullOrBlank()) return null
            val file = File(filePath)
            if (!file.exists()) return null

            val boundsOptions = BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
            BitmapFactory.decodeFile(filePath, boundsOptions)
            if (boundsOptions.outWidth <= 0 || boundsOptions.outHeight <= 0) return null

            val sampleOptions = BitmapFactory.Options().apply {
                inSampleSize = calculateInSampleSize(boundsOptions, reqWidth, reqHeight)
            }
            val decoded = BitmapFactory.decodeFile(filePath, sampleOptions) ?: return null

            return try {
                roundCorners(decoded, cornerRadiusPx)
            } finally {
                if (!decoded.isRecycled) {
                    decoded.recycle()
                }
            }
        }

        private fun calculateInSampleSize(
            options: BitmapFactory.Options,
            reqWidth: Int,
            reqHeight: Int,
        ): Int {
            val (height, width) = options.outHeight to options.outWidth
            var inSampleSize = 1
            if (height > reqHeight || width > reqWidth) {
                val halfHeight = height / 2
                val halfWidth = width / 2
                while (halfHeight / inSampleSize >= reqHeight && halfWidth / inSampleSize >= reqWidth) {
                    inSampleSize *= 2
                }
            }
            return inSampleSize
        }

        private fun roundCorners(source: Bitmap, radiusPx: Float): Bitmap {
            val output = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(output)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val rect = Rect(0, 0, source.width, source.height)
            val rectF = RectF(rect)

            canvas.drawARGB(0, 0, 0, 0)
            canvas.drawRoundRect(rectF, radiusPx, radiusPx, paint)
            paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
            canvas.drawBitmap(source, rect, rect, paint)
            return output
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_APPLY_WALLPAPER) {
            handleApplyAction(context.applicationContext)
            return
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = buildRemoteViews(context, widgetData)
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    private fun handleApplyAction(appContext: Context) {
        val pendingResult = goAsync()
        refreshAllWidgets(appContext, applyLabelOverride = "SETTING...")

        applyExecutor.execute {
            var success = false
            try {
                val widgetData = HomeWidgetPlugin.getData(appContext)
                val wallpaperId = widgetData.getString(KEY_WALLPAPER_ID, null)?.trim().orEmpty()
                val fullPath = widgetData.getString(KEY_FULL_PATH, null)
                val phoneUrl = widgetData.getString(KEY_PHONE_URL, null)
                val thumbPath = widgetData.getString(KEY_IMAGE_PATH, null)
                val target = (widgetData.all[KEY_APPLY_TARGET] as? Number)?.toInt()
                    ?: WallpaperApplier.TARGET_BOTH

                val resolvedFilePath = resolveWallpaperFile(
                    context = appContext,
                    wallpaperId = wallpaperId,
                    fullPath = fullPath,
                    phoneUrl = phoneUrl,
                    thumbPath = thumbPath,
                )

                if (resolvedFilePath != null) {
                    WallpaperApplier.applyFromFile(appContext, resolvedFilePath, target)
                    success = true
                }
            } catch (_: Exception) {
                success = false
            } finally {
                val feedbackLabel = if (success) "APPLIED ✓" else "FAILED"
                mainHandler.post {
                    refreshAllWidgets(appContext, applyLabelOverride = feedbackLabel)
                }
                mainHandler.postDelayed({
                    refreshAllWidgets(appContext, applyLabelOverride = null)
                }, 2200L)
                pendingResult.finish()
            }
        }
    }

    private fun resolveWallpaperFile(
        context: Context,
        wallpaperId: String,
        fullPath: String?,
        phoneUrl: String?,
        thumbPath: String?,
    ): String? {
        if (!fullPath.isNullOrBlank() && File(fullPath).exists()) {
            return fullPath
        }

        if (!phoneUrl.isNullOrBlank()) {
            val safeId = wallpaperId.replace(Regex("[^A-Za-z0-9_-]"), "_").ifBlank { "current" }
            val cachedTarget = File(context.cacheDir, "widget_apply_$safeId.webp")
            if (cachedTarget.exists() && cachedTarget.length() > 0) {
                return cachedTarget.absolutePath
            }
            if (downloadToFile(phoneUrl, cachedTarget)) {
                return cachedTarget.absolutePath
            }
        }

        if (!thumbPath.isNullOrBlank() && File(thumbPath).exists()) {
            return thumbPath
        }
        return null
    }

    private fun downloadToFile(urlString: String, destination: File): Boolean {
        var connection: HttpURLConnection? = null
        return try {
            val url = URL(urlString)
            connection = (url.openConnection() as HttpURLConnection).apply {
                connectTimeout = 15000
                readTimeout = 20000
                instanceFollowRedirects = true
            }
            connection.connect()
            if (connection.responseCode !in 200..299) {
                return false
            }
            val tempFile = File(destination.parentFile, "${destination.name}.tmp")
            connection.inputStream.use { input ->
                FileOutputStream(tempFile).use { output ->
                    input.copyTo(output)
                }
            }
            if (destination.exists()) {
                destination.delete()
            }
            tempFile.renameTo(destination)
        } catch (_: Exception) {
            false
        } finally {
            connection?.disconnect()
        }
    }
}
