import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../models/wallpaper_model.dart';
import 'wallpaper_card.dart';

/// Clean 2-column smartphone wallpaper feed grid with bottom pagination loader
class WallpaperGridView extends StatelessWidget {
  final List<WallpaperModel> wallpapers;
  final ValueChanged<WallpaperModel> onWallpaperTap;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry? padding;
  final bool isLoadingMore;

  const WallpaperGridView({
    super.key,
    required this.wallpapers,
    required this.onWallpaperTap,
    this.scrollController,
    this.padding,
    this.isLoadingMore = false,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverPadding(
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 9 / 19.5,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final wallpaper = wallpapers[index];
                return WallpaperCard(
                  wallpaper: wallpaper,
                  onTap: () => onWallpaperTap(wallpaper),
                );
              },
              childCount: wallpapers.length,
            ),
          ),
        ),

        // Bottom pagination loader
        if (isLoadingMore)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.carbon.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
          )
        else
          const SliverToBoxAdapter(
            child: SizedBox(height: 24),
          ),
      ],
    );
  }
}
