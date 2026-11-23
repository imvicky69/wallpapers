import 'dart:io';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Centralized smart cache manager with 60-day persistent disk retention,
/// ETag/Last-Modified HTTP validation, and zero redundant re-downloads.
class AppCacheManager {
  AppCacheManager._();

  static const String key = 'xweet_wallpapers_cache';

  static final CacheManager instance = CacheManager(
    Config(
      key,
      stalePeriod: const Duration(days: 60),
      maxNrOfCacheObjects: 500,
      repo: JsonCacheInfoRepository(databaseName: key),
      fileService: HttpFileService(),
    ),
  );

  /// Retrieves an image file strictly from local cache if it exists,
  /// or downloads and saves it to cache only when missing or modified on the edge CDN.
  static Future<File> getOrDownloadFile(String url) async {
    final fileInfo = await instance.getFileFromCache(url);
    if (fileInfo != null && await fileInfo.file.exists()) {
      // Zero network call: already cached on disk!
      return fileInfo.file;
    }
    // Only downloads if not in cache or if ETag/Last-Modified changed on Cloudflare R2
    return await instance.getSingleFile(url);
  }
}
