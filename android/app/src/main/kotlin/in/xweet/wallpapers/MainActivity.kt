package `in`.xweet.wallpapers

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val CHANNEL = "in.xweet.wallpapers/setter"
    private val executor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "setWallpaper") {
                val filePath = call.argument<String>("filePath")
                val target = call.argument<Int>("target") ?: WallpaperApplier.TARGET_BOTH

                // Decode and set wallpaper on background thread to prevent UI freezing
                executor.execute {
                    try {
                        WallpaperApplier.applyFromFile(applicationContext, filePath, target)
                        runOnUiThread {
                            result.success(true)
                        }
                    } catch (e: WallpaperApplier.ApplyException) {
                        runOnUiThread {
                            result.error(e.code, e.message, null)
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
