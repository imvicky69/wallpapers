import 'dart:io';
import 'package:flutter/services.dart';
import '../storage/app_cache_manager.dart';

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
}
