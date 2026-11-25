package `in`.xweet.wallpapers

import android.app.WallpaperManager
import android.content.Context
import android.graphics.BitmapFactory
import android.os.Build
import java.io.File

/**
 * Shared native Android wallpaper applier used by both [MainActivity] and
 * background home-screen widget actions.
 */
object WallpaperApplier {
    const val TARGET_HOME = 1
    const val TARGET_LOCK = 2
    const val TARGET_BOTH = 3

    class ApplyException(
        val code: String,
        override val message: String,
        cause: Throwable? = null,
    ) : Exception(message, cause)

    /**
     * Decodes [filePath] and applies it to the requested Android wallpaper [target].
     * Must be invoked off the main thread.
     */
    fun applyFromFile(context: Context, filePath: String?, target: Int = TARGET_BOTH) {
        if (filePath.isNullOrBlank()) {
            throw ApplyException("INVALID_PATH", "File path cannot be null or empty")
        }

        val file = File(filePath)
        if (!file.exists()) {
            throw ApplyException("FILE_NOT_FOUND", "Wallpaper file does not exist")
        }

        val bitmap = BitmapFactory.decodeFile(filePath)
            ?: throw ApplyException("DECODE_FAILED", "Failed to decode wallpaper image")

        try {
            val manager = WallpaperManager.getInstance(context.applicationContext)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                val flags = when (target) {
                    TARGET_HOME -> WallpaperManager.FLAG_SYSTEM
                    TARGET_LOCK -> WallpaperManager.FLAG_LOCK
                    else -> WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
                }
                manager.setBitmap(bitmap, null, true, flags)
            } else {
                manager.setBitmap(bitmap)
            }
        } catch (e: ApplyException) {
            throw e
        } catch (e: Exception) {
            throw ApplyException(
                "SET_WALLPAPER_ERROR",
                e.localizedMessage ?: "Failed to set wallpaper",
                e,
            )
        } finally {
            if (!bitmap.isRecycled) {
                bitmap.recycle()
            }
        }
    }
}
