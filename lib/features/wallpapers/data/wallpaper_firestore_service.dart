import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/home_widget_service.dart';
import '../models/wallpaper_model.dart';

class WallpaperPageResult {
  final List<WallpaperModel> wallpapers;
  final DocumentSnapshot? lastDoc;
  final bool hasMore;

  const WallpaperPageResult({
    required this.wallpapers,
    this.lastDoc,
    required this.hasMore,
  });
}

class WallpaperFirestoreService {
  WallpaperFirestoreService._();
  static final WallpaperFirestoreService instance = WallpaperFirestoreService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  List<WallpaperModel> _memoryCache = [];

  List<WallpaperModel> get cachedWallpapers => _memoryCache;

  CollectionReference<Map<String, dynamic>> get _wallpapersRef =>
      _firestore.collection('wallpapers');

  /// Canonical display mapping for categories
  static const Map<String, String> categoryDisplayMap = {
    'flower': 'Flowers',
    'flowers': 'Flowers',
    'dark abstract': 'Dark Abstract',
    'amoled mobile': 'AMOLED',
    'amoled': 'AMOLED',
    'nature vertical': 'Nature',
    'nature': 'Nature',
    'lockscreen': 'Lockscreen',
    'anime vertical': 'Anime',
    'anime': 'Anime',
    'cool minimal': 'Minimal',
    'warm minimal': 'Minimal',
    'soft minimal': 'Minimal',
    'earthy minimal': 'Minimal',
    'minimal mobile': 'Minimal',
    'minimal': 'Minimal',
    'cool abstract': 'Abstract',
    'modern abstract': 'Abstract',
    'abstract': 'Abstract',
    'aesthetic portrait': 'Portraits',
    'warm neutral': 'Warm Neutral',
    'pastel abstract': 'Pastel',
    'pastel gradient': 'Pastel',
    'monochrome abstract': 'Monochrome',
    'earthy abstract': 'Earthy',
    'warm dark abstract': 'Dark Abstract',
    'warm dark minimal': 'Minimal',
  };

  /// Formats raw category names to friendly editorial titles
  static String formatCategoryName(String raw) {
    final clean = raw.trim().toLowerCase();
    if (categoryDisplayMap.containsKey(clean)) {
      return categoryDisplayMap[clean]!;
    }
    if (raw.isEmpty) return 'Curated';
    return raw
        .split(RegExp(r'[\s\-_]+'))
        .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
        .join(' ');
  }

  /// Extracts dynamic category/tag options with accurate counts for the selector bar
  static Map<String, int> computeTagCounts(List<WallpaperModel> wallpapers) {
    final counts = <String, int>{'ALL': wallpapers.length};

    for (final wp in wallpapers) {
      final tag = formatCategoryName(wp.category);
      counts[tag] = (counts[tag] ?? 0) + 1;
    }

    return counts;
  }

  /// Extracts ordered dynamic tags: 'ALL' first, followed by tags sorted by wallpaper count
  static List<String> extractDynamicTags(List<WallpaperModel> wallpapers) {
    final counts = computeTagCounts(wallpapers);
    final otherTags = counts.keys.where((t) => t != 'ALL').toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));

    return ['ALL', ...otherTags];
  }

  /// Matching helper: accurately tests whether a wallpaper matches a selected tag
  static bool matchesTag(WallpaperModel wallpaper, String selectedTag) {
    if (selectedTag.toUpperCase() == 'ALL') return true;

    final tNorm = selectedTag.toLowerCase().trim();
    final cNorm = wallpaper.category.toLowerCase().trim();
    final colNorm = wallpaper.collection.toLowerCase().trim();

    // 1. Direct or plural category match (e.g. "flower" <-> "flowers")
    if (cNorm == tNorm ||
        '${cNorm}s' == tNorm ||
        cNorm == '${tNorm}s') {
      return true;
    }

    // 2. Canonical category display name match
    final formattedCat = formatCategoryName(wallpaper.category).toLowerCase();
    if (formattedCat == tNorm || formattedCat.contains(tNorm)) {
      return true;
    }

    // 3. Partial category match (e.g. "AMOLED" in "AMOLED Mobile", "Nature" in "Nature Vertical")
    if (cNorm.contains(tNorm)) return true;

    // 4. Collection match (e.g. "Lockscreen" in "Mobile Lockscreen Edition")
    if (colNorm.contains(tNorm)) return true;

    // 5. Tags array match (e.g. wallpaper has "minimal" or "flowers" in tags)
    for (final t in wallpaper.tags) {
      final tn = t.toLowerCase().trim();
      if (tn == tNorm ||
          '${tn}s' == tNorm ||
          tn == '${tNorm}s' ||
          tn.contains(tNorm) ||
          tNorm.contains(tn)) {
        return true;
      }
    }

    return false;
  }

  /// Organizes wallpapers:
  /// - Filters by selectedTag
  /// - ALWAYS keeps all NEW wallpapers on top!
  /// - On pull to refresh: shuffles both NEW and other listings for fresh discovery!
  static List<WallpaperModel> organizeWallpapers(
    List<WallpaperModel> wallpapers, {
    required String selectedTag,
    bool shuffle = false,
  }) {
    final filtered = selectedTag.toUpperCase() == 'ALL'
        ? List<WallpaperModel>.from(wallpapers)
        : wallpapers.where((wp) => matchesTag(wp, selectedTag)).toList();

    final newWallpapers = filtered.where((wp) => wp.isNew).toList();
    final otherWallpapers = filtered.where((wp) => !wp.isNew).toList();

    if (shuffle) {
      // Pull-to-refresh: shuffle within groups, keeping ALL new on top
      newWallpapers.shuffle();
      otherWallpapers.shuffle();
    } else {
      // Initial order: sort newest first by createdAt
      newWallpapers.sort((a, b) => (b.createdAt ?? 0).compareTo(a.createdAt ?? 0));
      otherWallpapers.sort((a, b) => (b.createdAt ?? 0).compareTo(a.createdAt ?? 0));
    }

    return [...newWallpapers, ...otherWallpapers];
  }

  /// Fetches all wallpapers from Firestore.
  /// If forceRefresh == true, queries the server to catch newly added wallpapers.
  /// Otherwise uses serverAndCache for instantaneous startup.
  Future<List<WallpaperModel>> fetchAllWallpapers({bool forceRefresh = false}) async {
    try {
      final snapshot = await _wallpapersRef.get(
        GetOptions(source: forceRefresh ? Source.server : Source.serverAndCache),
      );

      final list = snapshot.docs
          .map((doc) => WallpaperModel.fromFirestore(doc))
          .where((wp) => wp.hasValidPhoneAsset)
          .toList();

      if (list.isNotEmpty) {
        _memoryCache = list;
        unawaited(HomeWidgetService.instance.saveCatalogSnapshot(list));
      }

      return list;
    } catch (_) {
      // Offline fallback: try cache only if server query failed
      if (forceRefresh) {
        try {
          final cachedSnapshot = await _wallpapersRef.get(
            const GetOptions(source: Source.cache),
          );
          return cachedSnapshot.docs
              .map((doc) => WallpaperModel.fromFirestore(doc))
              .where((wp) => wp.hasValidPhoneAsset)
              .toList();
        } catch (_) {}
      }
      return [];
    }
  }

  /// Streams phone-ready wallpapers with optional category filtering
  Stream<List<WallpaperModel>> watchPhoneWallpapers({
    String? category,
    int limit = 30,
  }) {
    Query<Map<String, dynamic>> query = _wallpapersRef;

    if (category != null && category.isNotEmpty && category.toUpperCase() != 'ALL') {
      final normalizedCategory = category.trim();
      query = query.where('classification.category', isEqualTo: normalizedCategory);
    }

    query = query.limit(limit);

    return query.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => WallpaperModel.fromFirestore(doc))
          .where((wp) => wp.hasValidPhoneAsset)
          .toList();

      return organizeWallpapers(list, selectedTag: category ?? 'ALL');
    });
  }

  /// Paginated batch loader for dynamic infinite scrolling
  Future<WallpaperPageResult> fetchWallpapersPage({
    String? category,
    DocumentSnapshot? startAfterDoc,
    int pageSize = 12,
  }) async {
    try {
      Query<Map<String, dynamic>> query = _wallpapersRef;

      if (category != null && category.isNotEmpty && category.toUpperCase() != 'ALL') {
        query = query.where('classification.category', isEqualTo: category.trim());
      }

      if (startAfterDoc != null) {
        query = query.startAfterDocument(startAfterDoc);
      }

      query = query.limit(pageSize);

      final snapshot = await query.get(const GetOptions(source: Source.serverAndCache));
      final docs = snapshot.docs;

      final list = docs
          .map((doc) => WallpaperModel.fromFirestore(doc))
          .where((wp) => wp.hasValidPhoneAsset)
          .toList();

      final organized = organizeWallpapers(list, selectedTag: category ?? 'ALL');
      final hasMore = docs.length >= pageSize;
      final lastDoc = docs.isNotEmpty ? docs.last : null;

      return WallpaperPageResult(
        wallpapers: organized,
        lastDoc: lastDoc,
        hasMore: hasMore,
      );
    } catch (_) {
      return const WallpaperPageResult(
        wallpapers: [],
        lastDoc: null,
        hasMore: false,
      );
    }
  }
}
