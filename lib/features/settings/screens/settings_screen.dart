import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/wallpaper_setter_service.dart';
import '../../../core/storage/app_cache_manager.dart';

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
  PackageInfo _packageInfo = PackageInfo(
    appName: 'Xweet Wallpapers',
    packageName: 'in.xweet.wallpapers',
    version: '1.1.0',
    buildNumber: '2',
    buildSignature: '',
  );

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
    final pinSupported = await HomeWidgetService.instance.isPinSupported();
    final count = await HomeWidgetService.instance.getInstalledWidgetCount();
    if (mounted) {
      setState(() {
        _isPinSupported = pinSupported;
        _installedWidgetCount = count;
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

  @override
  Widget build(BuildContext context) {
    final versionDisplay = _packageInfo.version.isNotEmpty
        ? 'v${_packageInfo.version} (${_packageInfo.buildNumber})'
        : 'v1.1.0 (2)';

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
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          // Branding Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: Row(
              children: [
                Hero(
                  tag: 'xweet_brand_logo',
                  child: Image.asset(
                    'assets/xweet.png',
                    height: 48,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.wallpaper_rounded,
                      size: 38,
                      color: AppColors.carbon,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'XWEET',
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.carbon,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.signalLime,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.carbon, width: 1),
                            ),
                            child: Text(
                              'WALLPAPERS',
                              style: GoogleFonts.outfit(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: AppColors.carbon,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        versionDisplay,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.terrain,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Feedback & Interactions Section Header
          Text(
            'FEEDBACK & INTERACTIONS',
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.terrain,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: SwitchListTile(
              activeTrackColor: AppColors.signalLime,
              activeThumbColor: AppColors.carbon,
              title: Text(
                'Haptic Feedback',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w700,
                  color: AppColors.carbon,
                  fontSize: 15,
                ),
              ),
              subtitle: Text(
                'Tactile vibrations for previews, actions and framing',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: AppColors.terrain,
                ),
              ),
              secondary: const Icon(Icons.vibration_rounded, color: AppColors.carbon, size: 22),
              value: _hapticsEnabled,
              onChanged: (val) async {
                setState(() => _hapticsEnabled = val);
                await StorageService.instance.setHapticsEnabled(val);
                StorageService.instance.triggerHaptic();
              },
            ),
          ),

          const SizedBox(height: 24),

          // Home Screen Widget Section Header
          Text(
            'HOME SCREEN WIDGET',
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.terrain,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: const Icon(Icons.widgets_rounded, color: AppColors.carbon, size: 22),
                  title: Text(
                    _installedWidgetCount > 0
                        ? 'Home Widget Active ($_installedWidgetCount)'
                        : 'Xweet Home Screen Widget',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w700,
                      color: AppColors.carbon,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Text(
                    _isPinSupported
                        ? 'Preview, cycle, and apply wallpapers from your home screen'
                        : 'Long-press your home screen -> Widgets -> Xweet Wallpapers',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: AppColors.terrain,
                    ),
                  ),
                  trailing: _isPinSupported
                      ? TextButton(
                          onPressed: _requestPinWidget,
                          style: TextButton.styleFrom(
                            backgroundColor: AppColors.signalLime,
                            foregroundColor: AppColors.carbon,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(50),
                              side: const BorderSide(color: AppColors.carbon, width: 1),
                            ),
                          ),
                          child: Text(
                            'ADD',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : null,
                ),
                Divider(height: 1, color: AppColors.borderMuted),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Widget Feed Source',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w700,
                          color: AppColors.carbon,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Choose which wallpapers cycle when tapping NEXT',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: AppColors.terrain,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _buildWidgetChoiceChip(
                            label: 'All Wallpapers',
                            selected: _widgetSource == 'all',
                            onTap: () async {
                              StorageService.instance.triggerSelectionHaptic();
                              setState(() => _widgetSource = 'all');
                              await HomeWidgetService.instance.setWidgetSource('all');
                            },
                          ),
                          const SizedBox(width: 8),
                          _buildWidgetChoiceChip(
                            label: 'Favorites Only',
                            selected: _widgetSource == 'favorites',
                            onTap: () async {
                              StorageService.instance.triggerSelectionHaptic();
                              setState(() => _widgetSource = 'favorites');
                              await HomeWidgetService.instance.setWidgetSource('favorites');
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AppColors.borderMuted),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quick Apply Target',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w700,
                          color: AppColors.carbon,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Screen used when tapping APPLY on the widget',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: AppColors.terrain,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: WallpaperTarget.values.map((target) {
                          return _buildWidgetChoiceChip(
                            label: target.label,
                            selected: _widgetApplyTarget == target.id,
                            onTap: () async {
                              StorageService.instance.triggerSelectionHaptic();
                              setState(() => _widgetApplyTarget = target.id);
                              await HomeWidgetService.instance.setApplyTarget(target.id);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AppColors.borderMuted),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: const Icon(Icons.skip_next_rounded, color: AppColors.carbon, size: 22),
                  title: Text(
                    'Cycle Widget Wallpaper',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w700,
                      color: AppColors.carbon,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Text(
                    'Advance the home screen widget to the next pick now',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: AppColors.terrain,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.terrain),
                  onTap: _cycleWidgetNow,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Cache & Storage Section Header
          Text(
            'CACHE & STORAGE',
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.terrain,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: const Icon(Icons.cached_rounded, color: AppColors.carbon, size: 22),
                  title: Text(
                    'Smart Disk Caching',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w700,
                      color: AppColors.carbon,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Text(
                    '60-day persistent retention with zero duplicate edge downloads',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: AppColors.terrain,
                    ),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.signalLime.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.carbon.withValues(alpha: 0.2)),
                    ),
                    child: Text(
                      'ACTIVE',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.carbon,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                Divider(height: 1, color: AppColors.borderMuted),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 22),
                  title: Text(
                    'Clear Wallpaper Cache',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w700,
                      color: AppColors.error,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Text(
                    'Remove locally stored wallpaper files from disk',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: AppColors.terrain,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.terrain),
                  onTap: _clearCache,
                ),
              ],
            ),
          ),

          const SizedBox(height: 36),

          // Footer: A XWEET APP • URL Redirection to xweet.in
          Center(
            child: InkWell(
              onTap: _launchXweetWebsite,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderMuted),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'a xweet app',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.terrain,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: AppColors.terrain,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'xweet.in',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.carbon,
                        letterSpacing: 0.2,
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.carbon,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_outward_rounded,
                      size: 14,
                      color: AppColors.carbon,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Dynamic Version & Build Info
          Center(
            child: Text(
              versionDisplay,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.terrain.withValues(alpha: 0.6),
                letterSpacing: 0.4,
              ),
            ),
          ),

          const SizedBox(height: 24),
        ],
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: AppColors.carbon,
          ),
        ),
      ),
    );
  }
}
