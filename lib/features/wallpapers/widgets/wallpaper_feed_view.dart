import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../data/wallpaper_firestore_service.dart';
import '../models/wallpaper_model.dart';
import 'wallpaper_grid_view.dart';
import 'wallpaper_skeleton_card.dart';

/// Reactive feed controller handling loading, error, empty, and loaded content states
/// with pull-to-refresh and tactile error handling.
class WallpaperFeedView extends StatefulWidget {
  final String selectedCategory;
  final ValueChanged<WallpaperModel> onWallpaperTap;

  const WallpaperFeedView({
    super.key,
    required this.selectedCategory,
    required this.onWallpaperTap,
  });

  @override
  State<WallpaperFeedView> createState() => _WallpaperFeedViewState();
}

class _WallpaperFeedViewState extends State<WallpaperFeedView> {
  int _retryKey = 0;

  void _triggerRetry() {
    HapticFeedback.lightImpact();
    setState(() {
      _retryKey++;
    });
  }

  Future<void> _handleRefresh() async {
    HapticFeedback.lightImpact();
    setState(() {
      _retryKey++;
    });
    // Brief settling delay for smooth indicator animation
    await Future<void>.delayed(const Duration(milliseconds: 600));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<WallpaperModel>>(
      key: ValueKey('${widget.selectedCategory}_$_retryKey'),
      stream: WallpaperFirestoreService.instance.watchPhoneWallpapers(
        category: widget.selectedCategory,
      ),
      builder: (context, snapshot) {
        // State 1: Error State with friendly tactile UI
        if (snapshot.hasError) {
          final errorMsg = snapshot.error.toString();
          final isPermissionError = errorMsg.contains('PERMISSION_DENIED') ||
              errorMsg.contains('permission-denied') ||
              errorMsg.contains('insufficient permissions');

          return RefreshIndicator(
            color: AppColors.carbon,
            backgroundColor: AppColors.surfaceWhite,
            onRefresh: _handleRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
              children: [
                const SizedBox(height: 40),
                Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.borderMuted, width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.carbon.withValues(alpha: 0.05),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(
                      isPermissionError
                          ? Icons.lock_clock_rounded
                          : Icons.cloud_off_rounded,
                      size: 34,
                      color: isPermissionError ? AppColors.warning : AppColors.error,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  isPermissionError
                      ? 'Catalog Access Updating'
                      : 'Unable to Load Wallpapers',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    isPermissionError
                      ? 'Firestore security rules are being synchronized. Tap below or pull down to refresh.'
                      : 'Please check your network connection and try again.',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.terrain,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 28),
                Center(
                  child: ElevatedButton.icon(
                    onPressed: _triggerRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      'RETRY CONNECTION',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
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
          return RefreshIndicator(
            color: AppColors.carbon,
            backgroundColor: AppColors.surfaceWhite,
            onRefresh: _handleRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
              children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.borderMuted, width: 1.2),
                    ),
                    child: const Icon(
                      Icons.wallpaper_rounded,
                      size: 32,
                      color: AppColors.terrain,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'No wallpapers in this category',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Select another category or pull down to check for new drops.',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: AppColors.terrain,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        // State 4: Content Loaded with Pull-To-Refresh
        return RefreshIndicator(
          color: AppColors.carbon,
          backgroundColor: AppColors.surfaceWhite,
          onRefresh: _handleRefresh,
          child: WallpaperGridView(
            wallpapers: wallpapers,
            onWallpaperTap: widget.onWallpaperTap,
          ),
        );
      },
    );
  }
}
