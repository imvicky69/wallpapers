import 'package:flutter/foundation.dart';
import '../constants/app_constants.dart';

@immutable
class AppUpdateInfo {
  final String latestVersion;
  final int latestBuild;
  final int minimumBuild;
  final String title;
  final List<String> changelog;
  final String storeUrl;

  const AppUpdateInfo({
    required this.latestVersion,
    required this.latestBuild,
    required this.minimumBuild,
    required this.title,
    required this.changelog,
    required this.storeUrl,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    final rawChangelog = json['changelog'];
    final changelogList = rawChangelog is List
        ? rawChangelog
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    final latestBuild = _parseInt(json['latestBuild'], fallback: 1);
    final minimumBuild = _parseInt(json['minimumBuild'], fallback: 1);
    final rawStoreUrl = json['storeUrl']?.toString().trim() ?? '';

    return AppUpdateInfo(
      latestVersion: json['latestVersion']?.toString().trim() ?? '1.0.0',
      latestBuild: latestBuild < 1 ? 1 : latestBuild,
      minimumBuild: minimumBuild < 1 ? 1 : minimumBuild,
      title: json['title']?.toString().trim() ?? AppConstants.appName,
      changelog: changelogList,
      storeUrl: rawStoreUrl.isNotEmpty
          ? rawStoreUrl
          : AppConstants.defaultPlayStoreUrl,
    );
  }

  Map<String, dynamic> toJson() => {
        'latestVersion': latestVersion,
        'latestBuild': latestBuild,
        'minimumBuild': minimumBuild,
        'title': title,
        'changelog': changelog,
        'storeUrl': storeUrl,
      };
}

@immutable
class AppBannerInfo {
  final bool enabled;
  final String message;

  const AppBannerInfo({
    required this.enabled,
    required this.message,
  });

  factory AppBannerInfo.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const AppBannerInfo(enabled: false, message: '');
    }
    return AppBannerInfo(
      enabled: json['enabled'] == true,
      message: json['message']?.toString().trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'message': message,
      };
}

@immutable
class AppRemoteConfig {
  final int schemaVersion;
  final String appId;
  final AppUpdateInfo update;
  final AppBannerInfo maintenance;
  final AppBannerInfo announcement;
  final Map<String, dynamic> customConfig;

  const AppRemoteConfig({
    required this.schemaVersion,
    required this.appId,
    required this.update,
    required this.maintenance,
    required this.announcement,
    this.customConfig = const {},
  });

  factory AppRemoteConfig.fromJson(Map<String, dynamic> json) {
    final updateMap = json['update'] is Map<String, dynamic>
        ? json['update'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final maintMap = json['maintenance'] is Map<String, dynamic>
        ? json['maintenance'] as Map<String, dynamic>
        : null;
    final annMap = json['announcement'] is Map<String, dynamic>
        ? json['announcement'] as Map<String, dynamic>
        : null;
    final customMap = json['customConfig'] is Map<String, dynamic>
        ? json['customConfig'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return AppRemoteConfig(
      schemaVersion: _parseInt(json['schemaVersion'], fallback: 1),
      appId: json['appId']?.toString().trim() ?? 'wallpapers',
      update: AppUpdateInfo.fromJson(updateMap),
      maintenance: AppBannerInfo.fromJson(maintMap),
      announcement: AppBannerInfo.fromJson(annMap),
      customConfig: Map<String, dynamic>.unmodifiable(customMap),
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'appId': appId,
        'update': update.toJson(),
        'maintenance': maintenance.toJson(),
        'announcement': announcement.toJson(),
        if (customConfig.isNotEmpty) 'customConfig': customConfig,
      };
}

int _parseInt(dynamic value, {required int fallback}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}
