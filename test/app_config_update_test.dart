import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xweet_wallpapers/core/models/app_remote_config.dart';
import 'package:xweet_wallpapers/core/services/app_config_service.dart';
import 'package:xweet_wallpapers/core/services/storage_service.dart';
import 'package:xweet_wallpapers/core/theme/app_theme.dart';
import 'package:xweet_wallpapers/core/widgets/app_update_dialog.dart';
import 'package:xweet_wallpapers/features/settings/screens/settings_screen.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Xweet Wallpapers',
      packageName: 'in.xweet.wallpapers',
      version: '1.2.0',
      buildNumber: '3',
      buildSignature: '',
    );
    await StorageService.instance.init();
    AppConfigService.instance.debugFetcher = null;
    AppConfigService.instance.debugTodayProvider = null;
    AppConfigService.instance.debugBuildNumberProvider = null;
  });

  tearDown(() {
    AppConfigService.instance.debugFetcher = null;
    AppConfigService.instance.debugTodayProvider = null;
    AppConfigService.instance.debugBuildNumberProvider = null;
  });

  String sampleConfigJson({
    String latestVersion = '1.3.0',
    int latestBuild = 4,
    int minimumBuild = 3,
  }) {
    return jsonEncode({
      'schemaVersion': 1,
      'appId': 'wallpapers',
      'update': {
        'latestVersion': latestVersion,
        'latestBuild': latestBuild,
        'minimumBuild': minimumBuild,
        'title': 'Xweet Wallpapers',
        'changelog': [
          'New AMOLED editorial packs',
          'Faster R2 thumbnail caching',
        ],
      },
      'maintenance': {'enabled': false, 'message': ''},
      'announcement': {'enabled': false, 'message': ''},
    });
  }

  test('checks remote config once per calendar day and respects offline mode', () async {
    int fetchCalls = 0;
    String currentDay = '2026-12-01';

    AppConfigService.instance.debugTodayProvider = () => currentDay;
    AppConfigService.instance.debugBuildNumberProvider = () async => 3;
    AppConfigService.instance.debugFetcher = (_) async {
      fetchCalls++;
      return sampleConfigJson(latestBuild: 4, minimumBuild: 3);
    };

    final first = await AppConfigService.instance.checkDailyConfig();
    expect(fetchCalls, equals(1));
    expect(first.status, equals(AppUpdateStatus.optional));
    expect(first.shouldShowDialog, isTrue);

    await AppConfigService.instance.markUpdateDialogShownToday();

    final second = await AppConfigService.instance.checkDailyConfig();
    expect(fetchCalls, equals(1));
    expect(second.shouldShowDialog, isFalse);

    // Offline next day with forced minimumBuild in cache must never block user.
    currentDay = '2026-12-02';
    AppConfigService.instance.debugFetcher = (_) async =>
        sampleConfigJson(latestBuild: 4, minimumBuild: 4);
    final onlineForce = await AppConfigService.instance.checkDailyConfig();
    expect(onlineForce.status, equals(AppUpdateStatus.force));
    expect(onlineForce.shouldShowDialog, isTrue);

    currentDay = '2026-12-03';
    AppConfigService.instance.debugFetcher = (_) async => null;
    final offlineFallback = await AppConfigService.instance.checkDailyConfig();
    expect(offlineFallback.isLiveFetchSuccess, isFalse);
    expect(offlineFallback.shouldShowDialog, isFalse);
  });

  testWidgets('AppUpdateDialog supports optional and force update flows', (
    WidgetTester tester,
  ) async {
    final config = AppRemoteConfig.fromJson(
      jsonDecode(sampleConfigJson(latestVersion: '1.3.0')) as Map<String, dynamic>,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => AppUpdateDialog.show(
                context: context,
                config: config,
                isForce: false,
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    expect(find.text('UPDATE AVAILABLE'), findsOneWidget);
    expect(find.text('Xweet Wallpapers v1.3.0'), findsOneWidget);
    expect(find.text('New AMOLED editorial packs'), findsOneWidget);
    expect(find.byKey(const ValueKey('wp_app_update_later_button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('wp_app_update_later_button')));
    await tester.pumpAndSettle();
    expect(find.text('UPDATE AVAILABLE'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AppUpdateDialog(config: config, isForce: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('UPDATE REQUIRED'), findsOneWidget);
    expect(find.byKey(const ValueKey('wp_app_update_later_button')), findsNothing);
    expect(find.byKey(const ValueKey('wp_app_update_now_button')), findsOneWidget);
  });

  testWidgets('SettingsScreen shows update badge on version and opens update details dialog', (
    WidgetTester tester,
  ) async {
    AppConfigService.instance.debugTodayProvider = () => '2026-12-01';
    AppConfigService.instance.debugBuildNumberProvider = () async => 3;
    AppConfigService.instance.debugFetcher = (_) async =>
        sampleConfigJson(latestVersion: '1.3.0', latestBuild: 4, minimumBuild: 3);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('wp_settings_update_badge')), findsOneWidget);
    expect(find.text('UPDATE v1.3.0'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('wp_settings_update_badge')));
    await tester.pumpAndSettle();

    expect(find.text('UPDATE AVAILABLE'), findsOneWidget);
    expect(find.text('New AMOLED editorial packs'), findsOneWidget);
  });
}
