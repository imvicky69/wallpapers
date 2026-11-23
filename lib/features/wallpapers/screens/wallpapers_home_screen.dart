import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/xweet_app_header.dart';
import '../../settings/screens/settings_screen.dart';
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
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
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
