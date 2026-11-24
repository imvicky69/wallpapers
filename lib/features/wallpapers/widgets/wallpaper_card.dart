import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/widgets/favorite_feedback.dart';
import '../models/wallpaper_model.dart';
import 'wallpaper_thumbnail_image.dart';

/// Clean tactile wallpaper feed card formatted in smartphone 9:19.5 aspect ratio
class WallpaperCard extends StatelessWidget {
  final WallpaperModel wallpaper;
  final VoidCallback onTap;

  const WallpaperCard({
    super.key,
    required this.wallpaper,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 9 / 19.5,
      child: GestureDetector(
        onTap: () {
          StorageService.instance.triggerHaptic();
          onTap();
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.borderMuted,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.carbon.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Image layer with Hero transition
                Hero(
                  tag: 'wallpaper_${wallpaper.id}',
                  child: WallpaperThumbnailImage(
                    wallpaper: wallpaper,
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),

                // Subtle bottom gradient vignette for text legibility
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 90,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          AppColors.carbon.withValues(alpha: 0.75),
                          AppColors.carbon.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),

                // Top badges (NEW or FEATURED)
                if (wallpaper.isNew || wallpaper.isFeatured)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: wallpaper.isNew
                            ? AppColors.signalLime
                            : AppColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.carbon, width: 1),
                      ),
                      child: Text(
                        wallpaper.isNew ? 'NEW' : 'FEATURED',
                        style: GoogleFonts.outfit(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppColors.carbon,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),

                // Heart Favorite Button with reactive status and tactile feedback
                Positioned(
                  top: 8,
                  right: 8,
                  child: ValueListenableBuilder<Set<String>>(
                    valueListenable: StorageService.instance.favoritesNotifier,
                    builder: (context, favorites, _) {
                      final isFav = favorites.contains(wallpaper.id);
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () async {
                          final added =
                              await StorageService.instance.toggleFavorite(wallpaper.id);
                          if (context.mounted) {
                            FavoriteFeedback.show(
                              context,
                              isAdded: added,
                              title: wallpaper.title,
                            );
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isFav
                                ? AppColors.surfaceWhite
                                : Colors.black.withValues(alpha: 0.38),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isFav
                                  ? const Color(0xFFFF3B30)
                                  : Colors.white.withValues(alpha: 0.25),
                              width: 1.1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Icon(
                              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              size: 16,
                              color: isFav ? const Color(0xFFFF3B30) : Colors.white,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Bottom metadata label
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        wallpaper.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.surfaceWhite,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: wallpaper.paletteColorParsed,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              wallpaper.categoryDisplayName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.surfaceWhite.withValues(alpha: 0.8),
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
