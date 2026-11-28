package `in`.xweet.wallpapers

import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val CHANNEL = "in.xweet.wallpapers/setter"
    private val WIDGET_UTILS_CHANNEL = "in.xweet.wallpapers/widget_utils"
    private val executor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setWallpaper" -> {
                    val filePath = call.argument<String>("filePath")
                    val target = call.argument<Int>("target") ?: WallpaperApplier.TARGET_BOTH
                    runWallpaperTask(result) {
                        WallpaperApplier.applyFromFile(applicationContext, filePath, target)
                    }
                }
                "setPairedWallpaper" -> {
                    val lockFilePath = call.argument<String>("lockFilePath")
                    val homeFilePath = call.argument<String>("homeFilePath")
                    runWallpaperTask(result) {
                        WallpaperApplier.applyPairedFromFiles(
                            applicationContext,
                            lockFilePath,
                            homeFilePath,
                        )
                    }
                }
                "supportsPairedWallpaper" -> {
                    result.success(WallpaperApplier.supportsPairedWallpaper())
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_UTILS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "canScheduleExactAlarms" -> {
                    val alarmManager = getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                    val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        alarmManager?.canScheduleExactAlarms() ?: false
                    } else {
                        true
                    }
                    result.success(canExact)
                }
                "requestExactAlarmPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        try {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    } else {
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun runWallpaperTask(result: MethodChannel.Result, block: () -> Unit) {
        // Decode and set wallpaper on background thread to prevent UI freezing
        executor.execute {
            try {
                block()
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
    }
}
