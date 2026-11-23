import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  late SharedPreferences _prefs;

  static const String _keyHapticsEnabled = 'haptics_enabled';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  bool get hapticsEnabled => _prefs.getBool(_keyHapticsEnabled) ?? true;

  Future<void> setHapticsEnabled(bool value) async {
    await _prefs.setBool(_keyHapticsEnabled, value);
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
