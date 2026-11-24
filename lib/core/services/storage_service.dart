import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  late SharedPreferences _prefs;

  static const String _keyHapticsEnabled = 'haptics_enabled';
  static const String _keyFavorites = 'favorite_wallpaper_ids';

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
}
