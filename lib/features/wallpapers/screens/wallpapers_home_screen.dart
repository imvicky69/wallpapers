import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/widgets/xweet_app_header.dart';
import '../../settings/screens/settings_screen.dart';
import '../../widgets/screens/clock_widget_studio_screen.dart';
import 'favorites_screen.dart';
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
  List<String> _categories = const [
    'ALL',
    'Flowers',
    'Dark Abstract',
    'AMOLED',
    'Minimal',
    'Nature',
    'Lockscreen',
  ];
  Map<String, int> _tagCounts = const {};
  StreamSubscription<Uri?>? _widgetClickSub;
  bool _isOpeningWidgetDeepLink = false;

  @override
  void initState() {
    super.initState();
    _initWidgetDeepLinks();
  }

  @override
  void dispose() {
    _widgetClickSub?.cancel();
    super.dispose();
  }

  void _initWidgetDeepLinks() {
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetUri);
    _widgetClickSub = HomeWidget.widgetClicked.listen(_handleWidgetUri);
  }

  Future<void> _handleWidgetUri(Uri? uri) async {
    if (uri == null || _isOpeningWidgetDeepLink) return;
    if (uri.scheme != 'xweet') return;

    if (uri.host == 'clock') {
      final targetTab = uri.pathSegments.contains('flip')
          ? ClockStudioTab.flip
          : ClockStudioTab.classic;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openClockStudio(initialTab: targetTab);
      });
      return;
    }

    if (uri.host != 'wallpaper') return;

    final wallpaperId =
        uri.pathSegments.isNotEmpty ? uri.pathSegments.first.trim() : '';
    if (wallpaperId.isEmpty) return;

    _isOpeningWidgetDeepLink = true;
    try {
      final wallpaper =
          await HomeWidgetService.instance.findWallpaperById(wallpaperId);
      if (!mounted || wallpaper == null) return;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        WallpaperPreviewModal.show(context, wallpaper);
      });
    } finally {
      _isOpeningWidgetDeepLink = false;
    }
  }

  void _onCategorySelected(String category) {
    setState(() {
      _selectedCategory = category;
    });
  }

  void _onTagsAvailable(List<String> tags, Map<String, int> counts) {
    if (mounted) {
      setState(() {
        _categories = tags;
        _tagCounts = counts;
      });
    }
  }

  void _onWallpaperTap(WallpaperModel wallpaper) {
    WallpaperPreviewModal.show(context, wallpaper);
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  void _openFavorites() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FavoritesScreen()),
    );
  }

  void _openClockStudio({ClockStudioTab initialTab = ClockStudioTab.classic}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClockWidgetStudioScreen(initialTab: initialTab),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Header with logo, brand text, favorites and settings buttons
            XweetAppHeader(
              onSettingsTap: _openSettings,
              onFavoritesTap: _openFavorites,
            ),

            // 2. Dynamic, tactile category filter chips with live counts
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: CategoryFilterBar(
                categories: _categories,
                selectedCategory: _selectedCategory,
                counts: _tagCounts,
                onCategorySelected: _onCategorySelected,
              ),
            ),

            // 3. Dynamic wallpaper feed with pull-to-refresh shuffle and NEW on top
            Expanded(
              child: WallpaperFeedView(
                selectedCategory: _selectedCategory,
                onWallpaperTap: _onWallpaperTap,
                onTagsAvailable: _onTagsAvailable,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
