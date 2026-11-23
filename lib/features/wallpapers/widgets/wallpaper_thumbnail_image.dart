import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/storage/app_cache_manager.dart';
import '../models/wallpaper_model.dart';
import 'dominant_color_placeholder.dart';

/// High-performance WebP image renderer streamed from Cloudflare R2 Edge CDN
/// using AppCacheManager (60-day smart caching, zero re-downloads) and zero-latency
/// dominant color placeholders.
class WallpaperThumbnailImage extends StatelessWidget {
  final WallpaperModel wallpaper;
  final BorderRadius? borderRadius;
  final BoxFit fit;

  const WallpaperThumbnailImage({
    super.key,
    required this.wallpaper,
    this.borderRadius,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(18);

    return ClipRRect(
      borderRadius: radius,
      child: CachedNetworkImage(
        imageUrl: wallpaper.phoneThumbnailUrl,
        cacheManager: AppCacheManager.instance,
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 200),
        fadeOutDuration: const Duration(milliseconds: 100),
        placeholder: (context, url) => DominantColorPlaceholder(
          color: wallpaper.dominantColorParsed,
          borderRadius: radius,
        ),
        errorWidget: (context, url, error) => Container(
          color: wallpaper.dominantColorParsed,
          child: Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: AppColors.surfaceWhite.withValues(alpha: 0.6),
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}
