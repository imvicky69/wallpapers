import 'package:cloud_firestore/cloud_firestore.dart';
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

  CollectionReference<Map<String, dynamic>> get _wallpapersRef =>
      _firestore.collection('wallpapers');

  /// Streams phone-ready wallpapers with optional category filtering
  Stream<List<WallpaperModel>> watchPhoneWallpapers({
    String? category,
    int limit = 30,
  }) {
    Query<Map<String, dynamic>> query = _wallpapersRef;

    // Filter by category if specified and not 'ALL'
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

      list.sort((a, b) {
        final aTime = a.createdAt ?? 0;
        final bTime = b.createdAt ?? 0;
        return bTime.compareTo(aTime);
      });

      return list;
    });
  }

  /// Paginated batch loader for dynamic infinite scrolling
  /// Requests wallpapers in clean chunks (default pageSize = 12)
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

      list.sort((a, b) {
        final aTime = a.createdAt ?? 0;
        final bTime = b.createdAt ?? 0;
        return bTime.compareTo(aTime);
      });

      final hasMore = docs.length >= pageSize;
      final lastDoc = docs.isNotEmpty ? docs.last : null;

      return WallpaperPageResult(
        wallpapers: list,
        lastDoc: lastDoc,
        hasMore: hasMore,
      );
    } catch (_) {
      // Offline fallback
      return const WallpaperPageResult(
        wallpapers: [],
        lastDoc: null,
        hasMore: false,
      );
    }
  }
}
