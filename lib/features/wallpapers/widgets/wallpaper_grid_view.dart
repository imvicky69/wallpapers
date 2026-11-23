import 'package:flutter/material.dart';
import '../models/wallpaper_model.dart';
import 'wallpaper_card.dart';

/// Clean 2-column smartphone wallpaper feed grid
class WallpaperGridView extends StatelessWidget {
  final List<WallpaperModel> wallpapers;
  final ValueChanged<WallpaperModel> onWallpaperTap;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry? padding;

  const WallpaperGridView({
    super.key,
    required this.wallpapers,
    required this.onWallpaperTap,
    this.scrollController,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      controller: scrollController,
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 9 / 19.5,
      ),
      itemCount: wallpapers.length,
      itemBuilder: (context, index) {
        final wallpaper = wallpapers[index];
        return WallpaperCard(
          wallpaper: wallpaper,
          onTap: () => onWallpaperTap(wallpaper),
        );
      },
    );
  }
}
