import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';
import '../../features/wallpapers/models/apple_pair_style_config.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  late SharedPreferences _prefs;

  static const String _keyHapticsEnabled = 'haptics_enabled';
  static const String _keyFavorites = 'favorite_wallpaper_ids';
  static const String _keyWidgetSource = 'widget_source';
  static const String _keyWidgetApplyTarget = 'widget_apply_target';
  static const String _keyWidgetCatalogSnapshot = 'widget_catalog_snapshot';
  static const String _keyClockWidgetConfig = 'clock_widget_config';
  static const String _keyFlipClockConfig = 'flip_clock_config';
  static const String _keyApplePairStyleConfig = 'apple_pair_style_config';

  /// Reactive notifier for real-time favorite status across feed, cards, modal and header
  final ValueNotifier<Set<String>> favoritesNotifier = ValueNotifier<Set<String>>({});

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final favList = _prefs.getStringList(_keyFavorites) ?? [];
    favoritesNotifier.value = favList.toSet();
  }

  bool get hapticsEnabled => _prefs.getBool(_keyHapticsEnabled) ?? true;

  Future<void> setHapticsEnabled(bool value) async {
    await _prefs.setBool(_keyHapticsEnabled, value);
  }

  /// Source pool for widget cycling: 'all' or 'favorites'
  String get widgetSource => _prefs.getString(_keyWidgetSource) ?? 'all';

  Future<void> setWidgetSource(String value) async {
    await _prefs.setString(_keyWidgetSource, value);
  }

  /// Target screen ID for home widget quick-apply: 1 (Home), 2 (Lock), 3 (Both)
  int get widgetApplyTargetId => _prefs.getInt(_keyWidgetApplyTarget) ?? 3;

  Future<void> setWidgetApplyTargetId(int value) async {
    await _prefs.setInt(_keyWidgetApplyTarget, value);
  }

  String? get widgetCatalogSnapshot => _prefs.getString(_keyWidgetCatalogSnapshot);

  Future<void> setWidgetCatalogSnapshot(String json) async {
    await _prefs.setString(_keyWidgetCatalogSnapshot, json);
  }

  String? get clockWidgetConfigJson => _prefs.getString(_keyClockWidgetConfig);

  Future<void> setClockWidgetConfigJson(String json) async {
    await _prefs.setString(_keyClockWidgetConfig, json);
  }

  String? get flipClockConfigJson => _prefs.getString(_keyFlipClockConfig);

  Future<void> setFlipClockConfigJson(String json) async {
    await _prefs.setString(_keyFlipClockConfig, json);
  }

  ApplePairStyleConfig get applePairStyleConfig =>
      ApplePairStyleConfig.fromJsonString(
        _prefs.getString(_keyApplePairStyleConfig),
      );

  Future<void> setApplePairStyleConfig(ApplePairStyleConfig config) async {
    await _prefs.setString(_keyApplePairStyleConfig, config.toJsonString());
  }

  /// Check if a wallpaper ID is currently favorited
  bool isFavorite(String id) => favoritesNotifier.value.contains(id);

  /// Current set of favorited wallpaper IDs
  Set<String> get favoriteIds => favoritesNotifier.value;

  /// Toggles favorite status with haptic feedback and persistence
  Future<bool> toggleFavorite(String id) async {
    final current = Set<String>.from(favoritesNotifier.value);
    final isFav = current.contains(id);
    if (isFav) {
      current.remove(id);
      triggerHaptic();
    } else {
      current.add(id);
      triggerHeavyHaptic();
    }
    await _prefs.setStringList(_keyFavorites, current.toList());
    favoritesNotifier.value = current;
    return !isFav;
  }

  /// Explicitly removes a wallpaper ID from favorites
  Future<void> removeFavorite(String id) async {
    final current = Set<String>.from(favoritesNotifier.value);
    if (current.remove(id)) {
      await _prefs.setStringList(_keyFavorites, current.toList());
      favoritesNotifier.value = current;
      triggerHaptic();
    }
  }

  void triggerHaptic() {
    if (!hapticsEnabled) return;
    HapticFeedback.lightImpact();
  }

  void triggerHeavyHaptic() {
    if (!hapticsEnabled) return;
    HapticFeedback.heavyImpact();
  }

  void triggerSelectionHaptic() {
    if (!hapticsEnabled) return;
    HapticFeedback.selectionClick();
  }

  // App Remote Config Cache (Once-a-day update check)
  String? get appConfigLastCheckDate =>
      _prefs.getString(AppConstants.keyAppConfigLastCheckDate);

  Future<void> setAppConfigLastCheckDate(String dateStr) async {
    await _prefs.setString(AppConstants.keyAppConfigLastCheckDate, dateStr);
  }

  String? get appConfigLastPromptDate =>
      _prefs.getString(AppConstants.keyAppConfigLastPromptDate);

  Future<void> setAppConfigLastPromptDate(String dateStr) async {
    await _prefs.setString(AppConstants.keyAppConfigLastPromptDate, dateStr);
  }

  String? get appConfigCachedJson =>
      _prefs.getString(AppConstants.keyAppConfigCachedJson);

  Future<void> setAppConfigCachedJson(String rawJson) async {
    await _prefs.setString(AppConstants.keyAppConfigCachedJson, rawJson);
  }
}
