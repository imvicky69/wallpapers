import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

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

  /// Downloads (or fetches from disk cache) the wallpaper image and applies it
  /// directly to the chosen Android target via native WallpaperManager.
  static Future<bool> applyWallpaper({
    required String imageUrl,
    required WallpaperTarget target,
  }) async {
    try {
      // 1. Fetch file from cache or stream directly from CDN edge
      final file = await DefaultCacheManager().getSingleFile(imageUrl);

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
}
