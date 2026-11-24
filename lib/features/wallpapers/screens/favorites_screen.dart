import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/storage_service.dart';
import '../data/wallpaper_firestore_service.dart';
import '../models/wallpaper_model.dart';
import '../widgets/wallpaper_card.dart';
import '../widgets/wallpaper_preview_modal.dart';
import '../widgets/wallpaper_skeleton_card.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<WallpaperModel> _allWallpapers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWallpapers();
  }

  Future<void> _loadWallpapers({bool forceRefresh = false}) async {
    final cached = WallpaperFirestoreService.instance.cachedWallpapers;
    if (cached.isNotEmpty && !forceRefresh) {
      setState(() {
        _allWallpapers = cached;
        _isLoading = false;
      });
      return;
    }

    try {
      final fetched = await WallpaperFirestoreService.instance.fetchAllWallpapers(
        forceRefresh: forceRefresh,
      );
      if (mounted) {
        setState(() {
          _allWallpapers = fetched;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: StorageService.instance.favoritesNotifier,
      builder: (context, favoriteIds, _) {
        final favoriteWallpapers = _allWallpapers
            .where((wp) => favoriteIds.contains(wp.id))
            .toList();

        return Scaffold(
          backgroundColor: AppColors.paper,
          appBar: AppBar(
            backgroundColor: AppColors.paper,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: AppColors.carbon),
              onPressed: () {
                StorageService.instance.triggerSelectionHaptic();
                Navigator.of(context).pop();
              },
            ),
            title: Row(
              children: [
                Text(
                  'Favorites',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: favoriteIds.isNotEmpty
                        ? const Color(0xFFFF3B30).withValues(alpha: 0.12)
                        : AppColors.borderMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: favoriteIds.isNotEmpty
                          ? const Color(0xFFFF3B30).withValues(alpha: 0.4)
                          : AppColors.borderMuted,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    '${favoriteIds.length}',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: favoriteIds.isNotEmpty
                          ? const Color(0xFFFF3B30)
                          : AppColors.terrain,
                    ),
                  ),
                ),
              ],
            ),
          ),
          body: _buildBody(favoriteIds, favoriteWallpapers),
        );
      },
    );
  }

  Widget _buildBody(Set<String> favoriteIds, List<WallpaperModel> favoriteWallpapers) {
    if (_isLoading) {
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

    if (favoriteIds.isEmpty || favoriteWallpapers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.borderMuted, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.carbon.withValues(alpha: 0.05),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.favorite_border_rounded,
                    size: 42,
                    color: AppColors.terrain,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'No Favorites Yet',
                style: GoogleFonts.outfit(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.carbon,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap the heart icon on any wallpaper to add it to your personal favorites collection.',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.terrain,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: 220,
                child: ElevatedButton.icon(
                  onPressed: () {
                    StorageService.instance.triggerHaptic();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.explore_rounded, size: 18),
                  label: Text(
                    'EXPLORE WALLPAPERS',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.carbon,
                    foregroundColor: AppColors.paper,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.carbon,
      backgroundColor: AppColors.surfaceWhite,
      onRefresh: () => _loadWallpapers(forceRefresh: true),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 9 / 19.5,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final wallpaper = favoriteWallpapers[index];
                  return WallpaperCard(
                    wallpaper: wallpaper,
                    onTap: () {
                      WallpaperPreviewModal.show(context, wallpaper);
                    },
                  );
                },
                childCount: favoriteWallpapers.length,
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: SizedBox(height: 32),
          ),
        ],
      ),
    );
  }
}
