import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/app_remote_config.dart';
import '../../../core/services/app_config_service.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/wallpaper_setter_service.dart';
import '../../../core/storage/app_cache_manager.dart';
import '../../../core/widgets/app_update_dialog.dart';
import '../../widgets/screens/clock_widget_studio_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _hapticsEnabled;
  late String _widgetSource;
  late int _widgetApplyTarget;
  bool _isPinSupported = false;
  int _installedWidgetCount = 0;
  int _installedClockCount = 0;
  int _installedFlipCount = 0;
  bool _wallpaperWidgetExpanded = false;

  PackageInfo _packageInfo = PackageInfo(
    appName: 'Xweet Wallpapers',
    packageName: 'in.xweet.wallpapers',
    version: '1.2.0',
    buildNumber: '3',
    buildSignature: '',
  );
  AppRemoteConfig? _remoteConfig;
  AppUpdateStatus _updateStatus = AppUpdateStatus.none;

  @override
  void initState() {
    super.initState();
    _hapticsEnabled = StorageService.instance.hapticsEnabled;
    _widgetSource = StorageService.instance.widgetSource;
    _widgetApplyTarget = StorageService.instance.widgetApplyTargetId;
    _loadPackageInfo();
    _loadWidgetStatus();
  }

  Future<void> _loadWidgetStatus() async {
    final results = await Future.wait<dynamic>([
      HomeWidgetService.instance.isPinSupported(),
      HomeWidgetService.instance.getInstalledWidgetCount(),
      HomeWidgetService.instance.getInstalledClockWidgetCount(),
      HomeWidgetService.instance.getInstalledFlipClockWidgetCount(),
    ]);
    if (mounted) {
      setState(() {
        _isPinSupported = results[0] as bool;
        _installedWidgetCount = results[1] as int;
        _installedClockCount = results[2] as int;
        _installedFlipCount = results[3] as int;
      });
    }
  }

  Future<void> _requestPinWidget() async {
    StorageService.instance.triggerSelectionHaptic();
    await HomeWidgetService.instance.requestPinWidget();
    await Future.delayed(const Duration(milliseconds: 500));
    await _loadWidgetStatus();
  }

  Future<void> _cycleWidgetNow() async {
    StorageService.instance.triggerSelectionHaptic();
    await HomeWidgetService.instance.cycleNextWallpaper();
    StorageService.instance.triggerHeavyHaptic();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.carbon,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          'Home screen widget updated with next wallpaper',
          style: GoogleFonts.outfit(
            color: AppColors.paper,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _openClockStudio(ClockStudioTab tab) async {
    StorageService.instance.triggerSelectionHaptic();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClockWidgetStudioScreen(initialTab: tab),
      ),
    );
    await _loadWidgetStatus();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _packageInfo = info;
        });
      }
    } catch (_) {
      // Graceful fallback to default version info
    }

    final cached = AppConfigService.instance.getCachedConfig();
    final currentBuild = await AppConfigService.instance.getCurrentBuildNumber();
    if (mounted && cached != null) {
      setState(() {
        _remoteConfig = cached;
        _updateStatus = AppConfigService.instance.evaluateStatus(
          cached,
          currentBuild,
        );
      });
    }

    final checkResult = await AppConfigService.instance.checkDailyConfig();
    if (mounted && checkResult.config != null) {
      setState(() {
        _remoteConfig = checkResult.config;
        _updateStatus = checkResult.status;
      });
    }
  }

  void _openUpdateDetails() {
    if (_remoteConfig == null) return;
    StorageService.instance.triggerSelectionHaptic();
    AppUpdateDialog.show(
      context: context,
      config: _remoteConfig!,
      isForce: _updateStatus == AppUpdateStatus.force,
    );
  }

  Future<void> _launchXweetWebsite() async {
    StorageService.instance.triggerSelectionHaptic();
    final uri = Uri.parse('https://xweet.in');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open xweet.in')),
      );
    }
  }

  Future<void> _clearCache() async {
    StorageService.instance.triggerSelectionHaptic();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.error, width: 1.2),
          ),
          title: Text(
            'Clear Wallpaper Cache?',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.carbon,
            ),
          ),
          content: Text(
            'This will clear all locally saved high-res wallpaper files from your device storage. Wallpapers will re-download smoothly when viewed. This action cannot be undone.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: AppColors.terrain,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                'Cancel',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w700,
                  color: AppColors.terrain,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Clear All'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await AppCacheManager.instance.emptyCache();
      StorageService.instance.triggerHeavyHaptic();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.carbon,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text(
            'All wallpaper cache cleared successfully',
            style: GoogleFonts.outfit(
              color: AppColors.paper,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
  }

  String _wallpaperWidgetSummary() {
    final sourceLabel = _widgetSource == 'favorites' ? 'Favorites' : 'All picks';
    final targetLabel = WallpaperTarget.values
        .firstWhere(
          (t) => t.id == _widgetApplyTarget,
          orElse: () => WallpaperTarget.both,
        )
        .label;
    final prefix = _installedWidgetCount > 0
        ? '$_installedWidgetCount active'
        : 'Not added';
    return '$prefix • $sourceLabel • $targetLabel';
  }

  @override
  Widget build(BuildContext context) {
    final versionDisplay = _packageInfo.version.isNotEmpty
        ? 'v${_packageInfo.version} (${_packageInfo.buildNumber})'
        : 'v1.2.0 (3)';
    final totalClocks = _installedClockCount + _installedFlipCount;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.carbon),
          onPressed: () {
            StorageService.instance.triggerSelectionHaptic();
            Navigator.of(context).pop();
          },
        ),
        title: Text(
          'Settings',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.carbon,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
        children: [
          // Compact Brand Header Card
          Material(
            color: AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _updateStatus != AppUpdateStatus.none
                  ? _openUpdateDetails
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _updateStatus != AppUpdateStatus.none
                        ? AppColors.carbon
                        : AppColors.borderMuted,
                  ),
                ),
                child: Row(
                  children: [
                    Hero(
                      tag: 'xweet_brand_logo',
                      child: Image.asset(
                        'assets/xweet.png',
                        height: 36,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.wallpaper_rounded,
                          size: 30,
                          color: AppColors.carbon,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            'XWEET',
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.carbon,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.signalLime,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.carbon, width: 1),
                            ),
                            child: Text(
                              'WALLPAPERS',
                              style: GoogleFonts.outfit(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.carbon,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          versionDisplay,
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.terrain,
                          ),
                        ),
                        if (_updateStatus != AppUpdateStatus.none &&
                            _remoteConfig != null) ...[
                          const SizedBox(height: 3),
                          Container(
                            key: const ValueKey('wp_settings_update_badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.signalLime,
                              borderRadius: BorderRadius.circular(50),
                              border: Border.all(
                                color: AppColors.carbon,
                                width: 0.9,
                              ),
                            ),
                            child: Text(
                              'UPDATE v${_remoteConfig!.update.latestVersion}',
                              style: GoogleFonts.outfit(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: AppColors.carbon,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),
          _sectionHeader('PREFERENCES'),
          const SizedBox(height: 6),

          // Compact Haptics Card
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: SwitchListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 2,
              ),
              activeTrackColor: AppColors.signalLime,
              activeThumbColor: AppColors.carbon,
              secondary: _iconBadge(Icons.vibration_rounded),
              title: Text(
                'Haptic Feedback',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w700,
                  color: AppColors.carbon,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                'Tactile vibrations on actions & previews',
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  color: AppColors.terrain,
                ),
              ),
              value: _hapticsEnabled,
              onChanged: (val) async {
                setState(() => _hapticsEnabled = val);
                await StorageService.instance.setHapticsEnabled(val);
                StorageService.instance.triggerHaptic();
              },
            ),
          ),

          const SizedBox(height: 14),
          _sectionHeader('HOME SCREEN WIDGETS'),
          const SizedBox(height: 6),

          // Clock Widgets Card (2x2 Clock & 4x2 Flip Clock)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: () => _openClockStudio(ClockStudioTab.classic),
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    children: [
                      _iconBadge(
                        Icons.access_time_filled_rounded,
                        highlighted: true,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Clock Studio',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.carbon,
                                    fontSize: 14.5,
                                  ),
                                ),
                                if (totalClocks > 0) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.signalLime,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: AppColors.carbon,
                                        width: 0.9,
                                      ),
                                    ),
                                    child: Text(
                                      '$totalClocks ACTIVE',
                                      style: GoogleFonts.outfit(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.carbon,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              'Customize 2×2 Apple Clock & Flip Clock',
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                color: AppColors.terrain,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.terrain,
                        size: 20,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildClockShortcutButton(
                        icon: Icons.schedule_rounded,
                        title: 'Clock (2×2)',
                        count: _installedClockCount,
                        onTap: () => _openClockStudio(ClockStudioTab.classic),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildClockShortcutButton(
                        icon: Icons.flip_rounded,
                        title: 'Flip Clock (2×2)',
                        count: _installedFlipCount,
                        badge: 'NEW',
                        onTap: () => _openClockStudio(ClockStudioTab.flip),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Collapsible Wallpaper Widget Accordion Card
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _wallpaperWidgetExpanded
                    ? AppColors.carbon.withValues(alpha: 0.45)
                    : AppColors.borderMuted,
              ),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: () {
                    StorageService.instance.triggerSelectionHaptic();
                    setState(() {
                      _wallpaperWidgetExpanded = !_wallpaperWidgetExpanded;
                    });
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        _iconBadge(Icons.widgets_rounded),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Wallpaper Widget',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.carbon,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                _wallpaperWidgetSummary(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 11.5,
                                  color: AppColors.terrain,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_isPinSupported) ...[
                          GestureDetector(
                            onTap: _requestPinWidget,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.signalLime,
                                borderRadius: BorderRadius.circular(50),
                                border: Border.all(
                                  color: AppColors.carbon,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                'ADD',
                                style: GoogleFonts.outfit(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.carbon,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        AnimatedRotation(
                          turns: _wallpaperWidgetExpanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: AppColors.terrain,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                AnimatedCrossFade(
                  duration: const Duration(milliseconds: 200),
                  crossFadeState: _wallpaperWidgetExpanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  firstChild: const SizedBox.shrink(),
                  secondChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Divider(height: 1, color: AppColors.borderMuted),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Feed Source',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w700,
                                color: AppColors.carbon,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                _buildWidgetChoiceChip(
                                  label: 'All Wallpapers',
                                  selected: _widgetSource == 'all',
                                  onTap: () async {
                                    StorageService.instance
                                        .triggerSelectionHaptic();
                                    setState(() => _widgetSource = 'all');
                                    await HomeWidgetService.instance
                                        .setWidgetSource('all');
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildWidgetChoiceChip(
                                  label: 'Favorites Only',
                                  selected: _widgetSource == 'favorites',
                                  onTap: () async {
                                    StorageService.instance
                                        .triggerSelectionHaptic();
                                    setState(() => _widgetSource = 'favorites');
                                    await HomeWidgetService.instance
                                        .setWidgetSource('favorites');
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Quick Apply Target',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w700,
                                color: AppColors.carbon,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: WallpaperTarget.values.map((target) {
                                return _buildWidgetChoiceChip(
                                  label: target.label,
                                  selected: _widgetApplyTarget == target.id,
                                  onTap: () async {
                                    StorageService.instance
                                        .triggerSelectionHaptic();
                                    setState(
                                      () => _widgetApplyTarget = target.id,
                                    );
                                    await HomeWidgetService.instance
                                        .setApplyTarget(target.id);
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: AppColors.borderMuted),
                      InkWell(
                        onTap: _cycleWidgetNow,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.skip_next_rounded,
                                color: AppColors.carbon,
                                size: 19,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Cycle Widget Wallpaper Now',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.carbon,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.terrain,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          _sectionHeader('STORAGE'),
          const SizedBox(height: 6),

          // Compact Cache Clear Card
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 2,
              ),
              leading: _iconBadge(
                Icons.delete_outline_rounded,
                iconColor: AppColors.error,
                bgColor: AppColors.error.withValues(alpha: 0.08),
              ),
              title: Text(
                'Clear Wallpaper Cache',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                'Free local storage used by cached wallpapers',
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  color: AppColors.terrain,
                ),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.terrain,
                size: 20,
              ),
              onTap: _clearCache,
            ),
          ),

          const SizedBox(height: 20),

          // Compact Footer
          Center(
            child: InkWell(
              onTap: _launchXweetWebsite,
              borderRadius: BorderRadius.circular(50),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: AppColors.borderMuted),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'a xweet app',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.terrain,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 3.5,
                      height: 3.5,
                      decoration: const BoxDecoration(
                        color: AppColors.terrain,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'xweet.in',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.carbon,
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.carbon,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.arrow_outward_rounded,
                      size: 13,
                      color: AppColors.carbon,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: GoogleFonts.outfit(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.terrain,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _iconBadge(
    IconData icon, {
    bool highlighted = false,
    Color? iconColor,
    Color? bgColor,
  }) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: bgColor ??
            (highlighted ? AppColors.signalLime : AppColors.paper),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted ? AppColors.carbon : AppColors.borderMuted,
          width: highlighted ? 1.1 : 1,
        ),
      ),
      child: Icon(
        icon,
        color: iconColor ?? AppColors.carbon,
        size: 18,
      ),
    );
  }

  Widget _buildClockShortcutButton({
    required IconData icon,
    required String title,
    required int count,
    required VoidCallback onTap,
    String? badge,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderMuted),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.carbon),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.carbon,
                ),
              ),
            ),
            if (count > 0)
              Text(
                '($count)',
                style: GoogleFonts.outfit(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.terrain,
                ),
              )
            else if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.signalLime,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: AppColors.carbon, width: 0.8),
                ),
                child: Text(
                  badge,
                  style: GoogleFonts.outfit(
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    color: AppColors.carbon,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWidgetChoiceChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(50),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.signalLime : AppColors.paper,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(
            color: selected ? AppColors.carbon : AppColors.borderMuted,
            width: selected ? 1.3 : 1,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: AppColors.carbon,
          ),
        ),
      ),
    );
  }
}
