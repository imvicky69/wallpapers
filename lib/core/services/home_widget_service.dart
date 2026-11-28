import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';

import '../../features/wallpapers/data/wallpaper_firestore_service.dart';
import '../../features/wallpapers/models/wallpaper_model.dart';
import '../models/clock_widget_config.dart';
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
  static const String qualifiedClockAndroidName =
      'in.xweet.wallpapers.XweetClockWidgetProvider';
  static const String qualifiedFlipClockAndroidName =
      'in.xweet.wallpapers.XweetFlipClockWidgetProvider';

  static const String keyWallpaperId = 'widget_wallpaper_id';
  static const String keyWallpaperTitle = 'widget_wallpaper_title';
  static const String keyWallpaperCategory = 'widget_wallpaper_category';
  static const String keyImagePath = 'widget_image_path';
  static const String keyFullPath = 'widget_full_path';
  static const String keyPhoneUrl = 'widget_phone_url';
  static const String keyApplyTarget = 'widget_apply_target';

  static const String keyClockLayoutStyle = 'clock_layout_style';
  static const String keyClockThemeId = 'clock_theme_id';
  static const String keyClockAccentHex = 'clock_accent_hex';
  static const String keyClockUse24h = 'clock_use_24h';
  static const String keyClockShowDate = 'clock_show_date';
  static const String keyClockPillLabel = 'clock_pill_label';
  static const String keyClockWallpaperPath = 'clock_wallpaper_path';

  static const String keyFlipThemeId = 'flip_clock_theme_id';
  static const String keyFlipUse24h = 'flip_clock_use_24h';
  static const String keyFlipShowDate = 'flip_clock_show_date';

  static const MethodChannel _utilsChannel =
      MethodChannel('in.xweet.wallpapers/widget_utils');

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
      if (getClockConfig().theme.isWallpaperBackdrop) {
        await HomeWidget.updateWidget(
          qualifiedAndroidName: qualifiedClockAndroidName,
        );
      }
    }
  }

  /// Returns the saved Apple-style clock widget configuration.
  ClockWidgetConfig getClockConfig() {
    return ClockWidgetConfig.decode(
      StorageService.instance.clockWidgetConfigJson,
    );
  }

  /// Saves and pushes [config] (plus optional [backdropWallpaper]) to the
  /// Android Apple-style clock widget.
  Future<void> saveAndSyncClockConfig(
    ClockWidgetConfig config, {
    WallpaperModel? backdropWallpaper,
  }) async {
    await StorageService.instance.setClockWidgetConfigJson(config.encode());
    if (kIsWeb || !Platform.isAndroid) return;

    final futures = <Future<dynamic>>[
      HomeWidget.saveWidgetData<String>(keyClockLayoutStyle, config.layout.id),
      HomeWidget.saveWidgetData<String>(keyClockThemeId, config.theme.id),
      HomeWidget.saveWidgetData<String?>(keyClockAccentHex, config.accentHex),
      HomeWidget.saveWidgetData<bool>(keyClockUse24h, config.use24Hour),
      HomeWidget.saveWidgetData<bool>(keyClockShowDate, config.showDate),
      HomeWidget.saveWidgetData<String>(keyClockPillLabel, config.pillLabel),
    ];

    if (backdropWallpaper != null) {
      final url = backdropWallpaper.phoneThumbnailUrl.isNotEmpty
          ? backdropWallpaper.phoneThumbnailUrl
          : backdropWallpaper.phoneUrl;
      if (url.isNotEmpty) {
        final file = await AppCacheManager.getOrDownloadFile(url);
        final bytes = await file.readAsBytes();
        futures.add(
          HomeWidget.saveFile(keyClockWallpaperPath, bytes, extension: 'webp'),
        );
      }
    }

    await Future.wait(futures);
    await HomeWidget.updateWidget(
      qualifiedAndroidName: qualifiedClockAndroidName,
    );
  }

  Future<void> requestPinClockWidget() async {
    if (kIsWeb || !Platform.isAndroid) return;
    await HomeWidget.requestPinWidget(
      qualifiedAndroidName: qualifiedClockAndroidName,
    );
  }

  Future<int> getInstalledClockWidgetCount() async {
    if (kIsWeb || !Platform.isAndroid) return 0;
    try {
      final installed = await HomeWidget.getInstalledWidgets();
      return installed
          .where((w) =>
              w.androidClassName?.contains('XweetClockWidgetProvider') == true)
          .length;
    } catch (_) {
      return 0;
    }
  }

  /// Returns the saved minimal Flip Clock widget configuration.
  FlipClockConfig getFlipClockConfig() {
    return FlipClockConfig.decode(
      StorageService.instance.flipClockConfigJson,
    );
  }

  /// Saves and pushes [config] to the Android Flip Clock widget.
  Future<void> saveAndSyncFlipClockConfig(FlipClockConfig config) async {
    await StorageService.instance.setFlipClockConfigJson(config.encode());
    if (kIsWeb || !Platform.isAndroid) return;

    await Future.wait([
      HomeWidget.saveWidgetData<String>(keyFlipThemeId, config.theme.id),
      HomeWidget.saveWidgetData<bool>(keyFlipUse24h, config.use24Hour),
      HomeWidget.saveWidgetData<bool>(keyFlipShowDate, config.showDate),
    ]);
    await HomeWidget.updateWidget(
      qualifiedAndroidName: qualifiedFlipClockAndroidName,
    );
  }

  Future<void> requestPinFlipClockWidget() async {
    if (kIsWeb || !Platform.isAndroid) return;
    await HomeWidget.requestPinWidget(
      qualifiedAndroidName: qualifiedFlipClockAndroidName,
    );
  }

  Future<int> getInstalledFlipClockWidgetCount() async {
    if (kIsWeb || !Platform.isAndroid) return 0;
    try {
      final installed = await HomeWidget.getInstalledWidgets();
      return installed
          .where((w) =>
              w.androidClassName?.contains('XweetFlipClockWidgetProvider') ==
              true)
          .length;
    } catch (_) {
      return 0;
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      return await _utilsChannel.invokeMethod<bool>('canScheduleExactAlarms') ??
          true;
    } catch (_) {
      return true;
    }
  }

  Future<void> requestExactAlarmPermission() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _utilsChannel.invokeMethod<bool>('requestExactAlarmPermission');
    } catch (_) {}
  }

  List<WallpaperModel> loadCatalogSnapshot() => _loadCatalogSnapshot();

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
