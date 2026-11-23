package `in`.xweet.wallpapers

import android.app.WallpaperManager
import android.graphics.BitmapFactory
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val CHANNEL = "in.xweet.wallpapers/setter"
    private val executor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "setWallpaper") {
                val filePath = call.argument<String>("filePath")
                val target = call.argument<Int>("target") ?: 3 // 1: Home, 2: Lock, 3: Both

                if (filePath == null) {
                    result.error("INVALID_PATH", "File path cannot be null", null)
                    return@setMethodCallHandler
                }

                val file = File(filePath)
                if (!file.exists()) {
                    result.error("FILE_NOT_FOUND", "Wallpaper file does not exist", null)
                    return@setMethodCallHandler
                }

                // Decode and set wallpaper on background thread to prevent UI freezing
                executor.execute {
                    try {
                        val bitmap = BitmapFactory.decodeFile(filePath)
                        if (bitmap == null) {
                            runOnUiThread {
                                result.error("DECODE_FAILED", "Failed to decode wallpaper image", null)
                            }
                            return@execute
                        }

                        val manager = WallpaperManager.getInstance(applicationContext)

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            when (target) {
                                1 -> manager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_SYSTEM)
                                2 -> manager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_LOCK)
                                else -> manager.setBitmap(
                                    bitmap,
                                    null,
                                    true,
                                    WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
                                )
                            }
                        } else {
                            manager.setBitmap(bitmap)
                        }

                        runOnUiThread {
                            result.success(true)
                        }
                    } catch (e: Exception) {
                        runOnUiThread {
                            result.error("SET_WALLPAPER_ERROR", e.localizedMessage, null)
                        }
                    }
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
