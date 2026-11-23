import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../data/wallpaper_firestore_service.dart';
import '../models/wallpaper_model.dart';
import 'wallpaper_grid_view.dart';
import 'wallpaper_skeleton_card.dart';

/// Reactive feed controller handling loading, error, empty, and loaded content states
class WallpaperFeedView extends StatelessWidget {
  final String selectedCategory;
  final ValueChanged<WallpaperModel> onWallpaperTap;

  const WallpaperFeedView({
    super.key,
    required this.selectedCategory,
    required this.onWallpaperTap,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<WallpaperModel>>(
      stream: WallpaperFirestoreService.instance.watchPhoneWallpapers(
        category: selectedCategory,
      ),
      builder: (context, snapshot) {
        // State 1: Error
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    size: 48,
                    color: AppColors.error,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Unable to load wallpapers',
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.carbon,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Please check your connection and try again.',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      color: AppColors.terrain,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        // State 2: Initial Loading (Skeleton placeholders)
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 9 / 19.5,
            ),
            itemCount: 6,
            itemBuilder: (_, _) => const WallpaperSkeletonCard(),
          );
        }

        final wallpapers = snapshot.data ?? [];

        // State 3: Empty State
        if (wallpapers.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.borderMuted),
                    ),
                    child: const Icon(
                      Icons.wallpaper_rounded,
                      size: 30,
                      color: AppColors.terrain,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No wallpapers in this category',
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.carbon,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Try selecting another category or check back later.',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      color: AppColors.terrain,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        // State 4: Content Loaded
        return WallpaperGridView(
          wallpapers: wallpapers,
          onWallpaperTap: onWallpaperTap,
        );
      },
    );
  }
}
