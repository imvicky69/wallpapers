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

    fun supportsPairedWallpaper(): Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N

    /**
     * Decodes [filePath] and applies it to the requested Android wallpaper [target].
     * Must be invoked off the main thread.
     */
    fun applyFromFile(context: Context, filePath: String?, target: Int = TARGET_BOTH) {
        validateFile(filePath, label = "Wallpaper file")

        val manager = WallpaperManager.getInstance(context.applicationContext)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val flags = when (target) {
                TARGET_HOME -> WallpaperManager.FLAG_SYSTEM
                TARGET_LOCK -> WallpaperManager.FLAG_LOCK
                else -> WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
            }
            decodeAndSet(manager, filePath!!, flags)
        } else {
            decodeAndSet(manager, filePath!!, flags = null)
        }
    }

    /**
     * Applies [lockFilePath] to the lock screen and [homeFilePath] to the home screen.
     * Requires Android N (API 24+) for independent lock/system wallpaper flags.
     */
    fun applyPairedFromFiles(
        context: Context,
        lockFilePath: String?,
        homeFilePath: String?,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
            throw ApplyException(
                "UNSUPPORTED_OS",
                "Paired Lock & Home wallpapers require Android 7.0 or higher",
            )
        }

        validateFile(lockFilePath, label = "Lock screen wallpaper file")
        validateFile(homeFilePath, label = "Home screen wallpaper file")

        val manager = WallpaperManager.getInstance(context.applicationContext)
        decodeAndSet(manager, lockFilePath!!, WallpaperManager.FLAG_LOCK)
        decodeAndSet(manager, homeFilePath!!, WallpaperManager.FLAG_SYSTEM)
    }

    private fun validateFile(filePath: String?, label: String) {
        if (filePath.isNullOrBlank()) {
            throw ApplyException("INVALID_PATH", "$label path cannot be null or empty")
        }
        val file = File(filePath)
        if (!file.exists()) {
            throw ApplyException("FILE_NOT_FOUND", "$label does not exist")
        }
    }

    private fun decodeAndSet(manager: WallpaperManager, filePath: String, flags: Int?) {
        val bitmap = BitmapFactory.decodeFile(filePath)
            ?: throw ApplyException("DECODE_FAILED", "Failed to decode wallpaper image")

        try {
            if (flags != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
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
