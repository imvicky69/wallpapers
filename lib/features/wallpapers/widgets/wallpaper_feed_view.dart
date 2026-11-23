import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/storage_service.dart';
import '../data/wallpaper_firestore_service.dart';
import '../models/wallpaper_model.dart';
import 'wallpaper_grid_view.dart';
import 'wallpaper_skeleton_card.dart';

/// Dynamic wallpaper feed supporting:
/// - Real-time client-side tag filtering
/// - NEW wallpapers ALWAYS prioritized on top
/// - Pull-to-refresh dynamic shuffling
/// - Server re-sync and offline fallback
class WallpaperFeedView extends StatefulWidget {
  final String selectedCategory;
  final ValueChanged<WallpaperModel> onWallpaperTap;
  final void Function(List<String> tags, Map<String, int> counts)? onTagsAvailable;

  const WallpaperFeedView({
    super.key,
    required this.selectedCategory,
    required this.onWallpaperTap,
    this.onTagsAvailable,
  });

  @override
  State<WallpaperFeedView> createState() => _WallpaperFeedViewState();
}

class _WallpaperFeedViewState extends State<WallpaperFeedView> {
  final ScrollController _scrollController = ScrollController();
  List<WallpaperModel> _allWallpapers = [];
  List<WallpaperModel> _displayedWallpapers = [];

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadWallpapers();
  }

  @override
  void didUpdateWidget(covariant WallpaperFeedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedCategory != widget.selectedCategory) {
      _applyFilter(shuffle: false);
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _applyFilter({bool shuffle = false}) {
    if (_allWallpapers.isEmpty) return;
    setState(() {
      _displayedWallpapers = WallpaperFirestoreService.organizeWallpapers(
        _allWallpapers,
        selectedTag: widget.selectedCategory,
        shuffle: shuffle,
      );
    });
  }

  Future<void> _loadWallpapers({bool forceRefresh = false, bool shuffle = false}) async {
    if (_allWallpapers.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final fetched = await WallpaperFirestoreService.instance.fetchAllWallpapers(
        forceRefresh: forceRefresh,
      );

      if (!mounted) return;

      if (fetched.isEmpty && _allWallpapers.isEmpty) {
        setState(() {
          _errorMessage = 'No wallpapers found. Please check connection.';
          _isLoading = false;
        });
        return;
      }

      final tags = WallpaperFirestoreService.extractDynamicTags(fetched);
      final counts = WallpaperFirestoreService.computeTagCounts(fetched);
      widget.onTagsAvailable?.call(tags, counts);

      setState(() {
        _allWallpapers = fetched;
        _displayedWallpapers = WallpaperFirestoreService.organizeWallpapers(
          fetched,
          selectedTag: widget.selectedCategory,
          shuffle: shuffle,
        );
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (_allWallpapers.isEmpty) {
        setState(() {
          _errorMessage = 'Unable to load wallpapers. Please check connection.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleRefresh() async {
    StorageService.instance.triggerHaptic();
    await _loadWallpapers(forceRefresh: true, shuffle: true);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // State 1: Initial Loading Skeletons
    if (_isLoading && _displayedWallpapers.isEmpty) {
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

    // State 2: Error Screen with Retry
    if (_errorMessage != null && _displayedWallpapers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.borderMuted, width: 1.2),
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  size: 34,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Unable to load wallpapers',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.carbon,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Please check your connection and try again.',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: AppColors.terrain,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  StorageService.instance.triggerHaptic();
                  _loadWallpapers(forceRefresh: true);
                },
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
                  backgroundColor: AppColors.carbon,
                  foregroundColor: AppColors.paper,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // State 3: Empty Filter Match
    if (_displayedWallpapers.isEmpty) {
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
              'No wallpapers under "${widget.selectedCategory}"',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.carbon,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Select another tag or pull down to refresh catalog.',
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

    // State 4: Feed with Pull-To-Refresh Shuffling & NEW Always on Top
    return RefreshIndicator(
      color: AppColors.carbon,
      backgroundColor: AppColors.surfaceWhite,
      onRefresh: _handleRefresh,
      child: WallpaperGridView(
        wallpapers: _displayedWallpapers,
        scrollController: _scrollController,
        onWallpaperTap: widget.onWallpaperTap,
      ),
    );
  }
}
