import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';
import '../services/storage_service.dart';

class XweetAppHeader extends StatelessWidget {
  final VoidCallback onSettingsTap;
  final VoidCallback onFavoritesTap;

  const XweetAppHeader({
    super.key,
    required this.onSettingsTap,
    required this.onFavoritesTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border(
          bottom: BorderSide(color: AppColors.borderMuted, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Xweet Logo
          Hero(
            tag: 'xweet_brand_logo',
            child: Image.asset(
              'assets/xweet.png',
              height: 38,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.wallpaper_rounded,
                size: 32,
                color: AppColors.carbon,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Brand Wordmark
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'XWEET',
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.carbon,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.signalLime,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.carbon, width: 1),
                      ),
                      child: Text(
                        'WALLPAPERS',
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.carbon,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Action Buttons: Favorites & Settings
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Heart Favorites Button with live badge indicator
              ValueListenableBuilder<Set<String>>(
                valueListenable: StorageService.instance.favoritesNotifier,
                builder: (context, favorites, _) {
                  final hasFavorites = favorites.isNotEmpty;
                  return Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: hasFavorites
                            ? const Color(0xFFFF3B30).withValues(alpha: 0.3)
                            : AppColors.borderMuted,
                        width: 1,
                      ),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
                          onPressed: () {
                            StorageService.instance.triggerHaptic();
                            onFavoritesTap();
                          },
                          icon: Icon(
                            hasFavorites
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 20,
                            color: hasFavorites
                                ? const Color(0xFFFF3B30)
                                : AppColors.carbon,
                          ),
                          tooltip: 'Favorites (${favorites.length})',
                        ),
                        if (hasFavorites)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF3B30),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.surfaceWhite,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),

              // Settings Button
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.borderMuted, width: 1),
                ),
                child: IconButton(
                  onPressed: () {
                    StorageService.instance.triggerHaptic();
                    onSettingsTap();
                  },
                  icon: const Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: AppColors.carbon,
                  ),
                  tooltip: 'Settings',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
