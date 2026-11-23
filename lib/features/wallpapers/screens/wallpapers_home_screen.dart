import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/xweet_app_header.dart';
import '../models/wallpaper_model.dart';
import '../widgets/category_filter_bar.dart';
import '../widgets/wallpaper_feed_view.dart';
import '../widgets/wallpaper_preview_modal.dart';

class WallpapersHomeScreen extends StatefulWidget {
  const WallpapersHomeScreen({super.key});

  @override
  State<WallpapersHomeScreen> createState() => _WallpapersHomeScreenState();
}

class _WallpapersHomeScreenState extends State<WallpapersHomeScreen> {
  String _selectedCategory = 'ALL';
  final List<String> _categories = const [
    'ALL',
    'Dark Abstract',
    'Minimal',
    'Amoled',
    'Nature',
    'Textures',
  ];

  void _onCategorySelected(String category) {
    setState(() {
      _selectedCategory = category;
    });
  }

  void _onWallpaperTap(WallpaperModel wallpaper) {
    WallpaperPreviewModal.show(context, wallpaper);
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.terrain.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Settings',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderMuted),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Package Name',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.terrain,
                            ),
                          ),
                          Text(
                            AppConstants.packageName,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.carbon,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(color: AppColors.borderMuted, height: 1),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Direct CDN Edge',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.terrain,
                            ),
                          ),
                          Text(
                            'Cloudflare R2',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.carbon,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(color: AppColors.borderMuted, height: 1),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Database',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.terrain,
                            ),
                          ),
                          Text(
                            'Cloud Firestore',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.carbon,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Header with logo, brand text and settings button
            XweetAppHeader(
              onSettingsTap: _openSettings,
            ),

            // 2. Horizontal category filter chips
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: CategoryFilterBar(
                categories: _categories,
                selectedCategory: _selectedCategory,
                onCategorySelected: _onCategorySelected,
              ),
            ),

            // 3. Reactive, infinite 2-column smartphone feed
            Expanded(
              child: WallpaperFeedView(
                selectedCategory: _selectedCategory,
                onWallpaperTap: _onWallpaperTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
