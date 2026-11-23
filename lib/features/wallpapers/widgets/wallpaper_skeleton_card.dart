import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// Tactile skeleton placeholder for feed items during initial fetch
class WallpaperSkeletonCard extends StatefulWidget {
  const WallpaperSkeletonCard({super.key});

  @override
  State<WallpaperSkeletonCard> createState() => _WallpaperSkeletonCardState();
}

class _WallpaperSkeletonCardState extends State<WallpaperSkeletonCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 9 / 19.5,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              color: AppColors.terrain.withValues(alpha: _animation.value * 0.2),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.borderMuted,
                width: 1,
              ),
            ),
          );
        },
      ),
    );
  }
}
