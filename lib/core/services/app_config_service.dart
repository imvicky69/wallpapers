import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../constants/app_constants.dart';
import '../models/app_remote_config.dart';
import 'storage_service.dart';

enum AppUpdateStatus {
  none,
  optional,
  force,
}

class AppConfigCheckResult {
  final AppRemoteConfig? config;
  final AppUpdateStatus status;
  final int currentBuild;
  final bool shouldShowDialog;
  final bool isLiveFetchSuccess;

  const AppConfigCheckResult({
    required this.config,
    required this.status,
    required this.currentBuild,
    required this.shouldShowDialog,
    required this.isLiveFetchSuccess,
  });

  bool get hasUpdate => status != AppUpdateStatus.none;
}

typedef RemoteConfigFetcher = Future<String?> Function(Uri uri);
typedef DateStringProvider = String Function();
typedef BuildNumberProvider = Future<int> Function();

/// Offline-safe, once-a-day app configuration & update checker for Xweet Wallpapers.
///
/// - Checks `api.xweet.in/v1/apps/wallpapers/config` at most once per calendar day.
/// - Never blocks or force-stops the user when offline or unreachable.
/// - Prompts optional updates at most once per calendar day.
class AppConfigService {
  AppConfigService._();
  static final AppConfigService instance = AppConfigService._();

  @visibleForTesting
  RemoteConfigFetcher? debugFetcher;

  @visibleForTesting
  DateStringProvider? debugTodayProvider;

  @visibleForTesting
  BuildNumberProvider? debugBuildNumberProvider;

  bool _isChecking = false;

  String _todayString() {
    if (debugTodayProvider != null) return debugTodayProvider!();
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<int> getCurrentBuildNumber() async {
    if (debugBuildNumberProvider != null) {
      return debugBuildNumberProvider!();
    }
    try {
      final info = await PackageInfo.fromPlatform();
      final parsed = int.tryParse(info.buildNumber.trim());
      if (parsed != null && parsed > 0) return parsed;
    } catch (_) {
      // Fallback safely in test/unsupported environments.
    }
    return 3;
  }

  AppRemoteConfig? getCachedConfig() {
    final raw = StorageService.instance.appConfigCachedJson;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppRemoteConfig.fromJson(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  AppUpdateStatus evaluateStatus(AppRemoteConfig? config, int currentBuild) {
    if (config == null) return AppUpdateStatus.none;
    if (currentBuild < config.update.minimumBuild) {
      return AppUpdateStatus.force;
    }
    if (currentBuild < config.update.latestBuild) {
      return AppUpdateStatus.optional;
    }
    return AppUpdateStatus.none;
  }

  Future<void> markUpdateDialogShownToday() async {
    await StorageService.instance.setAppConfigLastPromptDate(_todayString());
  }

  /// Checks remote config once per calendar day (unless [forceRefresh] is true).
  ///
  /// When offline or if the fetch fails, returns gracefully without forcing
  /// a blocking dialog so offline browsing/cached wallpapers remain uninterrupted.
  Future<AppConfigCheckResult> checkDailyConfig({
    bool forceRefresh = false,
  }) async {
    final currentBuild = await getCurrentBuildNumber();
    final cached = getCachedConfig();

    if (_isChecking && !forceRefresh) {
      return AppConfigCheckResult(
        config: cached,
        status: evaluateStatus(cached, currentBuild),
        currentBuild: currentBuild,
        shouldShowDialog: false,
        isLiveFetchSuccess: false,
      );
    }

    _isChecking = true;
    try {
      final storage = StorageService.instance;
      final today = _todayString();
      final alreadyCheckedToday = storage.appConfigLastCheckDate == today;

      if (!forceRefresh && alreadyCheckedToday) {
        final status = evaluateStatus(cached, currentBuild);
        final alreadyPromptedToday = storage.appConfigLastPromptDate == today;
        final shouldShow = status == AppUpdateStatus.force ||
            (status == AppUpdateStatus.optional && !alreadyPromptedToday);

        return AppConfigCheckResult(
          config: cached,
          status: status,
          currentBuild: currentBuild,
          shouldShowDialog: shouldShow,
          isLiveFetchSuccess: false,
        );
      }

      final uri = Uri.parse(AppConstants.appConfigEndpoint);
      final rawJson = await _fetchRawJson(uri);

      if (rawJson == null || rawJson.isEmpty) {
        return AppConfigCheckResult(
          config: cached,
          status: evaluateStatus(cached, currentBuild),
          currentBuild: currentBuild,
          shouldShowDialog: false,
          isLiveFetchSuccess: false,
        );
      }

      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return AppConfigCheckResult(
          config: cached,
          status: evaluateStatus(cached, currentBuild),
          currentBuild: currentBuild,
          shouldShowDialog: false,
          isLiveFetchSuccess: false,
        );
      }

      final liveConfig = AppRemoteConfig.fromJson(decoded);
      await storage.setAppConfigCachedJson(jsonEncode(liveConfig.toJson()));
      await storage.setAppConfigLastCheckDate(today);

      final status = evaluateStatus(liveConfig, currentBuild);
      final alreadyPromptedToday = storage.appConfigLastPromptDate == today;
      final shouldShow = status == AppUpdateStatus.force ||
          (status == AppUpdateStatus.optional && !alreadyPromptedToday);

      return AppConfigCheckResult(
        config: liveConfig,
        status: status,
        currentBuild: currentBuild,
        shouldShowDialog: shouldShow,
        isLiveFetchSuccess: true,
      );
    } catch (_) {
      return AppConfigCheckResult(
        config: cached,
        status: evaluateStatus(cached, currentBuild),
        currentBuild: currentBuild,
        shouldShowDialog: false,
        isLiveFetchSuccess: false,
      );
    } finally {
      _isChecking = false;
    }
  }

  Future<String?> _fetchRawJson(Uri uri) async {
    if (debugFetcher != null) {
      return debugFetcher!(uri);
    }

    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 4);
    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 4));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request
          .close()
          .timeout(const Duration(seconds: 4));
      if (response.statusCode != HttpStatus.ok) {
        return null;
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 4));
      return body;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
