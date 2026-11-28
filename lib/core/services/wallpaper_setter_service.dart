import 'dart:io';
import 'package:flutter/services.dart';
import '../../features/wallpapers/models/apple_pair_style_config.dart';
import '../storage/app_cache_manager.dart';
import 'wallpaper_blur_service.dart';

enum WallpaperTarget {
  home(1, 'Home Screen'),
  lock(2, 'Lock Screen'),
  both(3, 'Both Screens');

  final int id;
  final String label;

  const WallpaperTarget(this.id, this.label);
}

class WallpaperSetterService {
  WallpaperSetterService._();

  static const MethodChannel _channel = MethodChannel('in.xweet.wallpapers/setter');

  /// Whether the current device supports independent Lock & Home wallpapers (Android 7.0+).
  static Future<bool> supportsPairedWallpaper() async {
    try {
      final bool? supported = await _channel.invokeMethod<bool>('supportsPairedWallpaper');
      return supported ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Applies the wallpaper directly to the chosen Android target via native WallpaperManager.
  /// Uses AppCacheManager to ensure zero redundant re-downloads if the asset is already in local cache.
  static Future<bool> applyWallpaper({
    required String imageUrl,
    required WallpaperTarget target,
  }) async {
    try {
      // 1. Fetch from local cache or stream once from CDN edge
      final File file = await AppCacheManager.getOrDownloadFile(imageUrl);

      // 2. Invoke native Android WallpaperManager channel
      final bool? success = await _channel.invokeMethod<bool>('setWallpaper', {
        'filePath': file.path,
        'target': target.id,
      });

      return success ?? false;
    } on PlatformException {
      rethrow;
    } catch (e) {
      throw Exception('Failed to apply wallpaper: $e');
    }
  }

  /// Applies a locally saved / custom cropped wallpaper file directly to the chosen Android target.
  static Future<bool> applyLocalFile({
    required File file,
    required WallpaperTarget target,
  }) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('setWallpaper', {
        'filePath': file.path,
        'target': target.id,
      });

      return success ?? false;
    } on PlatformException {
      rethrow;
    } catch (e) {
      throw Exception('Failed to apply custom cropped wallpaper: $e');
    }
  }

  /// Applies an Apple-style paired wallpaper:
  /// crisp original on Lock Screen + blurred/dimmed match on Home Screen.
  static Future<bool> applyApplePair({
    String? imageUrl,
    File? localLockFile,
    required ApplePairStyleConfig config,
    Color? dominantColor,
    void Function(String step)? onStep,
  }) async {
    if (localLockFile == null && (imageUrl == null || imageUrl.isEmpty)) {
      throw ArgumentError('Either imageUrl or localLockFile must be provided');
    }

    File? renderedHomeFile;
    try {
      onStep?.call('Preparing wallpaper...');
      final File lockFile =
          localLockFile ?? await AppCacheManager.getOrDownloadFile(imageUrl!);

      onStep?.call('Rendering blurred home screen...');
      renderedHomeFile = await WallpaperBlurService.renderHomeWallpaper(
        sourceFile: lockFile,
        config: config,
        dominantColor: dominantColor,
      );

      onStep?.call('Applying Lock & Home screens...');
      final bool? success = await _channel.invokeMethod<bool>('setPairedWallpaper', {
        'lockFilePath': lockFile.path,
        'homeFilePath': renderedHomeFile.path,
      });

      return success ?? false;
    } on PlatformException {
      rethrow;
    } catch (e) {
      throw Exception('Failed to apply Apple-style wallpaper pair: $e');
    } finally {
      if (renderedHomeFile != null) {
        try {
          if (await renderedHomeFile.exists()) {
            await renderedHomeFile.delete();
          }
        } catch (_) {
          // Best-effort cleanup
        }
      }
    }
  }
}
