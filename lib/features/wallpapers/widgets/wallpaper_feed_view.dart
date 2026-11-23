import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/storage_service.dart';
import '../data/wallpaper_firestore_service.dart';
import '../models/wallpaper_model.dart';
import 'wallpaper_grid_view.dart';
import 'wallpaper_skeleton_card.dart';

/// Dynamic, paginated wallpaper feed with infinite scrolling in small chunks (pageSize = 12),
/// zero-latency caching, and pull-to-refresh.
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
  static const int _pageSize = 12;

  final ScrollController _scrollController = ScrollController();
  final List<WallpaperModel> _wallpapers = [];

  DocumentSnapshot? _lastDocument;
  bool _isLoadingInitial = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadInitialBatch();
  }

  @override
  void didUpdateWidget(covariant WallpaperFeedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedCategory != widget.selectedCategory) {
      _loadInitialBatch();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoadingMore || !_hasMore) return;

    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;

    // Load next batch when user is within 350px from bottom
    if (currentScroll >= maxScroll - 350) {
      _loadMoreBatch();
    }
  }

  Future<void> _loadInitialBatch() async {
    setState(() {
      _isLoadingInitial = true;
      _errorMessage = null;
      _lastDocument = null;
      _hasMore = true;
      _wallpapers.clear();
    });

    try {
      final result = await WallpaperFirestoreService.instance.fetchWallpapersPage(
        category: widget.selectedCategory,
        pageSize: _pageSize,
      );

      if (!mounted) return;

      setState(() {
        _wallpapers.addAll(result.wallpapers);
        _lastDocument = result.lastDoc;
        _hasMore = result.hasMore;
        _isLoadingInitial = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoadingInitial = false;
      });
    }
  }

  Future<void> _loadMoreBatch() async {
    if (_isLoadingMore || !_hasMore || _lastDocument == null) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final result = await WallpaperFirestoreService.instance.fetchWallpapersPage(
        category: widget.selectedCategory,
        startAfterDoc: _lastDocument,
        pageSize: _pageSize,
      );

      if (!mounted) return;

      setState(() {
        _wallpapers.addAll(result.wallpapers);
        _lastDocument = result.lastDoc;
        _hasMore = result.hasMore;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingMore = false;
      });
    }
  }

  Future<void> _handleRefresh() async {
    StorageService.instance.triggerHaptic();
    await _loadInitialBatch();
  }

  @override
  Widget build(BuildContext context) {
    // State 1: Initial Loading Skeletons
    if (_isLoadingInitial) {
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

    // State 2: Error State
    if (_errorMessage != null && _wallpapers.isEmpty) {
      final isPermissionError = _errorMessage!.contains('PERMISSION_DENIED') ||
          _errorMessage!.contains('permission-denied') ||
          _errorMessage!.contains('insufficient permissions');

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
                  isPermissionError ? Icons.lock_clock_rounded : Icons.cloud_off_rounded,
                  size: 34,
                  color: isPermissionError ? AppColors.warning : AppColors.error,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isPermissionError ? 'Catalog Access Updating' : 'Unable to Load Wallpapers',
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
                onPressed: () {
                  StorageService.instance.triggerHaptic();
                  _loadInitialBatch();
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
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      );
    }

    // State 3: Empty State
    if (_wallpapers.isEmpty) {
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

    // State 4: Paginated Infinite Feed
    return RefreshIndicator(
      color: AppColors.carbon,
      backgroundColor: AppColors.surfaceWhite,
      onRefresh: _handleRefresh,
      child: WallpaperGridView(
        wallpapers: _wallpapers,
        scrollController: _scrollController,
        isLoadingMore: _isLoadingMore,
        onWallpaperTap: widget.onWallpaperTap,
      ),
    );
  }
}
