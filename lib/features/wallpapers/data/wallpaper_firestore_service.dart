import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/wallpaper_model.dart';

class WallpaperFirestoreService {
  WallpaperFirestoreService._();
  static final WallpaperFirestoreService instance = WallpaperFirestoreService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _wallpapersRef =>
      _firestore.collection('wallpapers');

  /// Streams phone-ready wallpapers with optional category filtering
  Stream<List<WallpaperModel>> watchPhoneWallpapers({
    String? category,
    int limit = 50,
  }) {
    Query<Map<String, dynamic>> query = _wallpapersRef;

    // Filter by category if specified and not 'ALL'
    if (category != null && category.isNotEmpty && category.toUpperCase() != 'ALL') {
      final normalizedCategory = category.trim();
      query = query.where('classification.category', isEqualTo: normalizedCategory);
    }

    // Limit stream snapshot size
    query = query.limit(limit);

    return query.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => WallpaperModel.fromFirestore(doc))
          // Filter to ensure only phone-compatible wallpapers are included
          .where((wp) => wp.hasValidPhoneAsset)
          .toList();

      // Sort by createdAt descending in memory (avoids requiring compound composite indexes on Firestore)
      list.sort((a, b) {
        final aTime = a.createdAt ?? 0;
        final bTime = b.createdAt ?? 0;
        return bTime.compareTo(aTime);
      });

      return list;
    });
  }

  /// One-shot fetch for phone wallpapers with pagination support
  Future<List<WallpaperModel>> fetchPhoneWallpapers({
    String? category,
    DocumentSnapshot? startAfterDoc,
    int limit = 20,
  }) async {
    try {
      Query<Map<String, dynamic>> query = _wallpapersRef;

      if (category != null && category.isNotEmpty && category.toUpperCase() != 'ALL') {
        query = query.where('classification.category', isEqualTo: category.trim());
      }

      if (startAfterDoc != null) {
        query = query.startAfterDocument(startAfterDoc);
      }

      query = query.limit(limit);

      final snapshot = await query.get(const GetOptions(source: Source.serverAndCache));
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
    } catch (e) {
      // Fallback to cache if offline
      final cachedSnapshot = await querySafeCache(category: category, limit: limit);
      return cachedSnapshot;
    }
  }

  /// Safe cache reader for offline support
  Future<List<WallpaperModel>> querySafeCache({
    String? category,
    int limit = 30,
  }) async {
    try {
      final snapshot = await _wallpapersRef.limit(limit).get(const GetOptions(source: Source.cache));
      var list = snapshot.docs
          .map((doc) => WallpaperModel.fromFirestore(doc))
          .where((wp) => wp.hasValidPhoneAsset)
          .toList();

      if (category != null && category.isNotEmpty && category.toUpperCase() != 'ALL') {
        list = list.where((wp) => wp.category.toLowerCase() == category.toLowerCase()).toList();
      }

      return list;
    } catch (_) {
      return [];
    }
  }
}
