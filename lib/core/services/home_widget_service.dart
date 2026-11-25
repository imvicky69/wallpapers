import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';

import '../../features/wallpapers/data/wallpaper_firestore_service.dart';
import '../../features/wallpapers/models/wallpaper_model.dart';
import '../storage/app_cache_manager.dart';
import 'storage_service.dart';

/// Top-level background entry point invoked by `home_widget` when the user
/// taps interactive controls (such as NEXT) on the Android home screen widget.
@pragma('vm:entry-point')
Future<void> homeWidgetInteractivityCallback(Uri? uri) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (uri == null) return;

  if (uri.scheme == 'xweet' && uri.host == 'widget' && uri.path == '/next') {
    await HomeWidgetService.instance.cycleNextWallpaper();
  }
}

/// Coordinates data synchronization, thumbnail caching, background cycling,
/// and pinning between the Flutter app and `XweetWallpaperWidgetProvider`.
class HomeWidgetService {
  HomeWidgetService._();
  static final HomeWidgetService instance = HomeWidgetService._();

  static const String qualifiedAndroidName =
      'in.xweet.wallpapers.XweetWallpaperWidgetProvider';

  static const String keyWallpaperId = 'widget_wallpaper_id';
  static const String keyWallpaperTitle = 'widget_wallpaper_title';
  static const String keyWallpaperCategory = 'widget_wallpaper_category';
  static const String keyImagePath = 'widget_image_path';
  static const String keyFullPath = 'widget_full_path';
  static const String keyPhoneUrl = 'widget_phone_url';
  static const String keyApplyTarget = 'widget_apply_target';

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    _initialized = true;
    try {
      await HomeWidget.registerInteractivityCallback(
        homeWidgetInteractivityCallback,
      );
      await HomeWidget.saveWidgetData<int>(
        keyApplyTarget,
        StorageService.instance.widgetApplyTargetId,
      );
    } catch (e) {
      debugPrint('HomeWidgetService init skipped: $e');
    }
  }

  /// Persists a lightweight snapshot of the catalog so background widget
  /// cycling and cold-start deep links work without waiting on Firestore.
  Future<void> saveCatalogSnapshot(List<WallpaperModel> wallpapers) async {
    if (kIsWeb || !Platform.isAndroid || wallpapers.isEmpty) return;

    try {
      final encoded = jsonEncode(wallpapers.map((w) => w.toJson()).toList());
      await StorageService.instance.setWidgetCatalogSnapshot(encoded);

      final currentId = await HomeWidget.getWidgetData<String>(keyWallpaperId);
      final currentImagePath = await HomeWidget.getWidgetData<String>(keyImagePath);
      final imageMissing = currentImagePath == null ||
          currentImagePath.isEmpty ||
          !await File(currentImagePath).exists();

      if (currentId == null || currentId.isEmpty || imageMissing) {
        final pool = _selectPool(wallpapers);
        final existing = currentId != null
            ? pool.where((w) => w.id == currentId).firstOrNull
            : null;
        final initial = existing ??
            pool.where((w) => w.isFeatured || w.isNew).firstOrNull ??
            pool.first;
        await syncWallpaperToWidget(initial);
      }
    } catch (e) {
      debugPrint('Failed to save widget catalog snapshot: $e');
    }
  }

  /// Syncs a specific [wallpaper] onto the Android home screen widget.
  Future<void> syncWallpaperToWidget(
    WallpaperModel wallpaper, {
    bool updateNative = true,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;

    final thumbUrl = wallpaper.phoneThumbnailUrl.isNotEmpty
        ? wallpaper.phoneThumbnailUrl
        : wallpaper.phoneUrl;
    final fullUrl = wallpaper.phoneUrl.isNotEmpty
        ? wallpaper.phoneUrl
        : wallpaper.phoneThumbnailUrl;

    if (thumbUrl.isEmpty) return;

    final thumbFile = await AppCacheManager.getOrDownloadFile(thumbUrl);
    final thumbBytes = await thumbFile.readAsBytes();

    final cachedFull = fullUrl.isNotEmpty
        ? await AppCacheManager.instance.getFileFromCache(fullUrl)
        : null;
    final fullPath = (cachedFull != null && await cachedFull.file.exists())
        ? cachedFull.file.path
        : null;

    await Future.wait([
      HomeWidget.saveWidgetData<String>(keyWallpaperId, wallpaper.id),
      HomeWidget.saveWidgetData<String>(keyWallpaperTitle, wallpaper.title),
      HomeWidget.saveWidgetData<String>(
        keyWallpaperCategory,
        wallpaper.categoryDisplayName,
      ),
      HomeWidget.saveWidgetData<String>(keyPhoneUrl, fullUrl),
      HomeWidget.saveWidgetData<String?>(keyFullPath, fullPath),
      HomeWidget.saveWidgetData<int>(
        keyApplyTarget,
        StorageService.instance.widgetApplyTargetId,
      ),
      HomeWidget.saveFile(keyImagePath, thumbBytes, extension: 'webp'),
    ]);

    if (updateNative) {
      await HomeWidget.updateWidget(qualifiedAndroidName: qualifiedAndroidName);
    }
  }

  /// Cycles to the next wallpaper in the user's configured widget pool
  /// (All Wallpapers or Favorites Only) and refreshes the widget.
  Future<void> cycleNextWallpaper() async {
    if (kIsWeb || !Platform.isAndroid) return;

    try {
      await StorageService.instance.init();
      final catalog = _loadCatalogSnapshot();
      if (catalog.isEmpty) return;

      final pool = _selectPool(catalog);
      if (pool.isEmpty) return;

      final currentId = await HomeWidget.getWidgetData<String>(keyWallpaperId);
      final currentIndex = pool.indexWhere((w) => w.id == currentId);
      final nextIndex =
          currentIndex >= 0 ? (currentIndex + 1) % pool.length : 0;

      await syncWallpaperToWidget(pool[nextIndex]);
    } catch (e) {
      debugPrint('Failed to cycle widget wallpaper: $e');
    }
  }

  /// Updates the quick-apply target stored for native background Apply calls.
  Future<void> setApplyTarget(int targetId) async {
    await StorageService.instance.setWidgetApplyTargetId(targetId);
    if (!kIsWeb && Platform.isAndroid) {
      await HomeWidget.saveWidgetData<int>(keyApplyTarget, targetId);
    }
  }

  /// Updates the widget pool source ('all' or 'favorites') and syncs if needed.
  Future<void> setWidgetSource(String source) async {
    await StorageService.instance.setWidgetSource(source);
    if (kIsWeb || !Platform.isAndroid) return;

    final catalog = _loadCatalogSnapshot();
    if (catalog.isEmpty) return;
    final pool = _selectPool(catalog);
    if (pool.isEmpty) return;

    final currentId = await HomeWidget.getWidgetData<String>(keyWallpaperId);
    final stillInPool = pool.any((w) => w.id == currentId);
    if (!stillInPool) {
      await syncWallpaperToWidget(pool.first);
    }
  }

  /// Resolves a wallpaper by [id] from memory cache, local snapshot, or Firestore.
  Future<WallpaperModel?> findWallpaperById(String id) async {
    if (id.isEmpty) return null;

    final memMatch = WallpaperFirestoreService.instance.cachedWallpapers
        .where((w) => w.id == id)
        .firstOrNull;
    if (memMatch != null) return memMatch;

    final snapshotMatch = _loadCatalogSnapshot()
        .where((w) => w.id == id)
        .firstOrNull;
    if (snapshotMatch != null) return snapshotMatch;

    final fetched =
        await WallpaperFirestoreService.instance.fetchAllWallpapers();
    return fetched.where((w) => w.id == id).firstOrNull;
  }

  Future<bool> isPinSupported() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await HomeWidget.isRequestPinWidgetSupported() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestPinWidget() async {
    if (kIsWeb || !Platform.isAndroid) return;
    await HomeWidget.requestPinWidget(
      qualifiedAndroidName: qualifiedAndroidName,
    );
  }

  Future<int> getInstalledWidgetCount() async {
    if (kIsWeb || !Platform.isAndroid) return 0;
    try {
      final installed = await HomeWidget.getInstalledWidgets();
      return installed
          .where((w) =>
              w.androidClassName?.contains('XweetWallpaperWidgetProvider') ==
              true)
          .length;
    } catch (_) {
      return 0;
    }
  }

  List<WallpaperModel> _selectPool(List<WallpaperModel> catalog) {
    final organized = WallpaperFirestoreService.organizeWallpapers(
      catalog,
      selectedTag: 'ALL',
    );
    if (StorageService.instance.widgetSource == 'favorites') {
      final favIds = StorageService.instance.favoriteIds;
      final favPool =
          organized.where((w) => favIds.contains(w.id)).toList();
      if (favPool.isNotEmpty) return favPool;
    }
    return organized;
  }

  List<WallpaperModel> _loadCatalogSnapshot() {
    final raw = StorageService.instance.widgetCatalogSnapshot;
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(WallpaperModel.fromJson)
          .where((w) => w.hasValidPhoneAsset)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
