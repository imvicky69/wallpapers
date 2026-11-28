import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/clock_widget_config.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/storage/app_cache_manager.dart';
import '../../wallpapers/data/wallpaper_firestore_service.dart';
import '../../wallpapers/models/wallpaper_model.dart';

enum ClockStudioTab { classic, flip }

class ClockWidgetStudioScreen extends StatefulWidget {
  final ClockStudioTab initialTab;

  const ClockWidgetStudioScreen({
    super.key,
    this.initialTab = ClockStudioTab.classic,
  });

  @override
  State<ClockWidgetStudioScreen> createState() =>
      _ClockWidgetStudioScreenState();
}

class _ClockWidgetStudioScreenState extends State<ClockWidgetStudioScreen>
    with WidgetsBindingObserver {
  late ClockStudioTab _activeTab;
  late ClockWidgetConfig _config;
  late FlipClockConfig _flipConfig;
  late TextEditingController _labelController;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();
  int _flipDemoOffsetMinutes = 0;

  List<WallpaperModel> _catalog = [];
  WallpaperModel? _selectedBackdrop;
  bool _isPinSupported = false;
  bool _canScheduleExactAlarms = true;
  int _installedClockCount = 0;
  int _installedFlipCount = 0;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activeTab = widget.initialTab;
    _config = HomeWidgetService.instance.getClockConfig();
    _flipConfig = HomeWidgetService.instance.getFlipClockConfig();
    _labelController = TextEditingController(text: _config.pillLabel);

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });

    _loadInitialData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _labelController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshExactAlarmStatus();
    }
  }

  Future<void> _refreshExactAlarmStatus() async {
    final canExact = await HomeWidgetService.instance.canScheduleExactAlarms();
    if (mounted) {
      setState(() => _canScheduleExactAlarms = canExact);
    }
  }

  Future<void> _loadInitialData() async {
    final pinSupported = await HomeWidgetService.instance.isPinSupported();
    final canExact = await HomeWidgetService.instance.canScheduleExactAlarms();
    final classicCount =
        await HomeWidgetService.instance.getInstalledClockWidgetCount();
    final flipCount =
        await HomeWidgetService.instance.getInstalledFlipClockWidgetCount();

    var wallpapers = WallpaperFirestoreService.instance.cachedWallpapers;
    if (wallpapers.isEmpty) {
      wallpapers = HomeWidgetService.instance.loadCatalogSnapshot();
    }
    if (wallpapers.isEmpty) {
      wallpapers = await WallpaperFirestoreService.instance.fetchAllWallpapers();
    }

    WallpaperModel? backdrop;
    if (wallpapers.isNotEmpty) {
      backdrop = _config.backdropWallpaperId != null
          ? wallpapers
              .where((w) => w.id == _config.backdropWallpaperId)
              .firstOrNull
          : null;
      backdrop ??= wallpapers.first;
    }

    if (mounted) {
      setState(() {
        _isPinSupported = pinSupported;
        _canScheduleExactAlarms = canExact;
        _installedClockCount = classicCount;
        _installedFlipCount = flipCount;
        _catalog = wallpapers.take(20).toList();
        _selectedBackdrop = backdrop;
      });
    }
  }

  Future<void> _applyCurrentWidget({bool pinAfter = false}) async {
    if (_isSaving) return;
    StorageService.instance.triggerHaptic();
    setState(() => _isSaving = true);

    try {
      if (_activeTab == ClockStudioTab.flip) {
        await HomeWidgetService.instance.saveAndSyncFlipClockConfig(_flipConfig);
        if (pinAfter && _isPinSupported) {
          await HomeWidgetService.instance.requestPinFlipClockWidget();
          await Future.delayed(const Duration(milliseconds: 400));
        }
        final count =
            await HomeWidgetService.instance.getInstalledFlipClockWidgetCount();
        if (!mounted) return;
        StorageService.instance.triggerHeavyHaptic();
        setState(() => _installedFlipCount = count);

        _showSnackBar(
          pinAfter
              ? 'Flip Clock saved & pin requested!'
              : 'Flip Clock widget updated!',
        );
      } else {
        final updated = _config.copyWith(
          pillLabel: _labelController.text.trim(),
          backdropWallpaperId: _selectedBackdrop?.id,
        );
        _config = updated;

        await HomeWidgetService.instance.saveAndSyncClockConfig(
          updated,
          backdropWallpaper:
              updated.theme.isWallpaperBackdrop ? _selectedBackdrop : null,
        );

        if (pinAfter && _isPinSupported) {
          await HomeWidgetService.instance.requestPinClockWidget();
          await Future.delayed(const Duration(milliseconds: 400));
        }

        final count =
            await HomeWidgetService.instance.getInstalledClockWidgetCount();
        if (!mounted) return;
        StorageService.instance.triggerHeavyHaptic();
        setState(() => _installedClockCount = count);

        _showSnackBar(
          pinAfter
              ? 'Clock widget saved & pin requested'
              : 'Apple-style clock widget updated!',
        );
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      _showSnackBar(
        e.message ??
            'Clock widget provider not found. Please rebuild and reinstall the app.',
        isError: true,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Failed to update clock widget: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.carbon,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text(
          text,
          maxLines: isError ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            color: AppColors.paper,
            fontWeight: FontWeight.w600,
            fontSize: isError ? 12 : 13,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = _activeTab == ClockStudioTab.flip
        ? _installedFlipCount
        : _installedClockCount;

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
        title: Row(
          children: [
            Text(
              'Clock Studio',
              style: GoogleFonts.outfit(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.carbon,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.signalLime,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.carbon, width: 1),
              ),
              child: Text(
                activeCount > 0 ? '$activeCount ACTIVE' : 'WIDGET',
                style: GoogleFonts.outfit(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: AppColors.carbon,
                ),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Widget Type Switcher (2x2 Clock vs 4x2 Flip Clock)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFE4E2D5),
                borderRadius: BorderRadius.circular(50),
                border: Border.all(color: AppColors.borderMuted),
              ),
              child: Row(
                children: [
                  _buildTabChip(
                    tab: ClockStudioTab.classic,
                    icon: Icons.access_time_filled_rounded,
                    label: 'Clock (2×2)',
                  ),
                  _buildTabChip(
                    tab: ClockStudioTab.flip,
                    icon: Icons.flip_rounded,
                    label: 'Flip Clock (2×2)',
                    badge: 'NEW',
                  ),
                ],
              ),
            ),
          ),

          // Live Preview Stage
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(20, 2, 20, 12),
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFE4E2D5),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: Column(
              children: [
                if (_activeTab == ClockStudioTab.classic)
                  _buildLiveClockPreview()
                else
                  _buildLiveFlipClockPreview(),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _activeTab == ClockStudioTab.classic
                          ? 'LIVE 2×2 HOME SCREEN PREVIEW'
                          : 'LIVE 2×2 FLIPPER • TURNS EVERY MINUTE',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.terrain,
                        letterSpacing: 0.8,
                      ),
                    ),
                    if (_activeTab == ClockStudioTab.flip) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          StorageService.instance.triggerSelectionHaptic();
                          setState(() => _flipDemoOffsetMinutes += 1);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.carbon,
                            borderRadius: BorderRadius.circular(50),
                          ),
                          child: Text(
                            'TEST FLIP',
                            style: GoogleFonts.outfit(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: AppColors.signalLime,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Scrollable Customization Controls
          Expanded(
            child: _activeTab == ClockStudioTab.classic
                ? _buildClassicControlsList()
                : _buildFlipControlsList(),
          ),

          // Bottom Action Bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              decoration: BoxDecoration(
                color: AppColors.paper,
                border: Border(top: BorderSide(color: AppColors.borderMuted)),
              ),
              child: Row(
                children: [
                  if (_isPinSupported) ...[
                    OutlinedButton.icon(
                      onPressed: _isSaving
                          ? null
                          : () => _applyCurrentWidget(pinAfter: true),
                      icon: const Icon(Icons.add_to_home_screen_rounded, size: 18),
                      label: const Text('PIN'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed:
                          _isSaving ? null : () => _applyCurrentWidget(),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.carbon,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        _isSaving
                            ? 'UPDATING...'
                            : (_activeTab == ClockStudioTab.flip
                                ? 'APPLY TO FLIP CLOCK'
                                : 'APPLY TO CLOCK WIDGET'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabChip({
    required ClockStudioTab tab,
    required IconData icon,
    required String label,
    String? badge,
  }) {
    final selected = _activeTab == tab;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_activeTab == tab) return;
          StorageService.instance.triggerSelectionHaptic();
          setState(() => _activeTab = tab);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.carbon : Colors.transparent,
            borderRadius: BorderRadius.circular(50),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? AppColors.signalLime : AppColors.carbon,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selected ? AppColors.paper : AppColors.carbon,
                  ),
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClassicControlsList() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        _sectionHeader('APPLE CLOCK STYLE'),
        const SizedBox(height: 8),
        Row(
          children: ClockLayoutStyle.values.map((style) {
            final selected = _config.layout == style;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: style != ClockLayoutStyle.values.last ? 8 : 0,
                ),
                child: InkWell(
                  onTap: () {
                    StorageService.instance.triggerSelectionHaptic();
                    setState(() {
                      _config = _config.copyWith(layout: style);
                    });
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.signalLime
                          : AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color:
                            selected ? AppColors.carbon : AppColors.borderMuted,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          style.label,
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.carbon,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          style.id == 'classic'
                              ? '12:45'
                              : (style.id == 'stacked' ? '12 / 45' : 'Serif'),
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.terrain,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),
        _sectionHeader('THEME'),
        const SizedBox(height: 8),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: ClockThemePreset.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final theme = ClockThemePreset.values[index];
              final selected = _config.theme == theme;
              return GestureDetector(
                onTap: () {
                  StorageService.instance.triggerSelectionHaptic();
                  setState(() {
                    _config = _config.copyWith(theme: theme);
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 106,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.surfaceColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color:
                          selected ? AppColors.signalLime : theme.borderColor,
                      width: selected ? 2.5 : 1.2,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: AppColors.carbon.withValues(alpha: 0.16),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '9:41',
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: theme.primaryColor,
                            ),
                          ),
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: theme.defaultAccentColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        theme.label,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: theme.secondaryColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        if (_config.theme.isWallpaperBackdrop && _catalog.isNotEmpty) ...[
          const SizedBox(height: 18),
          _sectionHeader('GLASS BACKDROP WALLPAPER'),
          const SizedBox(height: 8),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _catalog.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final wp = _catalog[index];
                final selected = _selectedBackdrop?.id == wp.id;
                return GestureDetector(
                  onTap: () {
                    StorageService.instance.triggerSelectionHaptic();
                    setState(() => _selectedBackdrop = wp);
                  },
                  child: Container(
                    width: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color:
                            selected ? AppColors.carbon : AppColors.borderMuted,
                        width: selected ? 2.5 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CachedNetworkImage(
                      imageUrl: wp.phoneThumbnailUrl,
                      cacheManager: AppCacheManager.instance,
                      fit: BoxFit.cover,
                    ),
                  ),
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 20),
        _sectionHeader('ACCENT TINT'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ClockAccentOption.presets.map((option) {
            final selected = _config.accentHex == option.hex;
            return InkWell(
              onTap: () {
                StorageService.instance.triggerSelectionHaptic();
                setState(() {
                  _config = option.hex == null
                      ? _config.copyWith(clearAccentHex: true)
                      : _config.copyWith(accentHex: option.hex);
                });
              },
              borderRadius: BorderRadius.circular(50),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: selected ? AppColors.carbon : AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(
                    color: selected ? AppColors.carbon : AppColors.borderMuted,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color:
                            option.color ?? _config.theme.defaultAccentColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.black26, width: 0.8),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      option.label,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected ? AppColors.paper : AppColors.carbon,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),
        _sectionHeader('FORMAT & BADGE'),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.borderMuted),
          ),
          child: Column(
            children: [
              SwitchListTile(
                activeTrackColor: AppColors.signalLime,
                activeThumbColor: AppColors.carbon,
                title: Text(
                  '24-Hour Clock',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.carbon,
                  ),
                ),
                subtitle: Text(
                  'Switch between 12h AM/PM and 24h military time',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: AppColors.terrain,
                  ),
                ),
                value: _config.use24Hour,
                onChanged: (val) {
                  StorageService.instance.triggerSelectionHaptic();
                  setState(() {
                    _config = _config.copyWith(use24Hour: val);
                  });
                },
              ),
              Divider(height: 1, color: AppColors.borderMuted),
              SwitchListTile(
                activeTrackColor: AppColors.signalLime,
                activeThumbColor: AppColors.carbon,
                title: Text(
                  'Show Date',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.carbon,
                  ),
                ),
                subtitle: Text(
                  'Turn off with Hidden label to zoom digits full-card',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: AppColors.terrain,
                  ),
                ),
                value: _config.showDate,
                onChanged: (val) {
                  StorageService.instance.triggerSelectionHaptic();
                  setState(() {
                    _config = _config.copyWith(showDate: val);
                  });
                },
              ),
              Divider(height: 1, color: AppColors.borderMuted),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Badge Label',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.carbon,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _labelController,
                      maxLength: 14,
                      onChanged: (val) {
                        setState(() {
                          _config = _config.copyWith(pillLabel: val.trim());
                        });
                      },
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.carbon,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Leave empty to hide pill & zoom clock',
                        filled: true,
                        fillColor: AppColors.paper,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: AppColors.borderMuted),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: AppColors.borderMuted),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: ['XWEET', 'STANDBY', 'FOCUS', ''].map((preset) {
                        final text = preset.isEmpty ? 'Hidden' : preset;
                        return ActionChip(
                          backgroundColor: AppColors.paper,
                          side: BorderSide(color: AppColors.borderMuted),
                          label: Text(
                            text,
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.carbon,
                            ),
                          ),
                          onPressed: () {
                            StorageService.instance.triggerSelectionHaptic();
                            _labelController.text = preset;
                            setState(() {
                              _config = _config.copyWith(pillLabel: preset);
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFlipControlsList() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        if (!_canScheduleExactAlarms) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.signalLime.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.carbon, width: 1.2),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.alarm_on_rounded,
                  size: 18,
                  color: AppColors.carbon,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Enable Exact Alarms so the Home widget flips right at :00 every minute.',
                    style: GoogleFonts.outfit(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.carbon,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () async {
                    StorageService.instance.triggerSelectionHaptic();
                    await HomeWidgetService.instance
                        .requestExactAlarmPermission();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.carbon,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Text(
                      'ENABLE',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.signalLime,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        _sectionHeader('FLIP CLOCK FINISH'),
        const SizedBox(height: 8),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: FlipClockTheme.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final theme = FlipClockTheme.values[index];
              final selected = _flipConfig.theme == theme;
              return GestureDetector(
                onTap: () {
                  StorageService.instance.triggerSelectionHaptic();
                  setState(() {
                    _flipConfig = _flipConfig.copyWith(theme: theme);
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 118,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.containerColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color:
                          selected ? AppColors.signalLime : theme.borderColor,
                      width: selected ? 2.5 : 1.2,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: AppColors.carbon.withValues(alpha: 0.16),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          _miniFlipChip('12', theme.tileColor, theme.hourColor),
                          const SizedBox(width: 4),
                          _miniFlipChip('58', theme.tileColor, theme.minuteColor),
                        ],
                      ),
                      Text(
                        theme.label,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: theme.secondaryColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 20),
        _sectionHeader('MINIMAL DISPLAY'),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.borderMuted),
          ),
          child: Column(
            children: [
              SwitchListTile(
                activeTrackColor: AppColors.signalLime,
                activeThumbColor: AppColors.carbon,
                title: Text(
                  '24-Hour Clock',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.carbon,
                  ),
                ),
                subtitle: Text(
                  'Hide AM/PM corner badge for pure minimal digits',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: AppColors.terrain,
                  ),
                ),
                value: _flipConfig.use24Hour,
                onChanged: (val) {
                  StorageService.instance.triggerSelectionHaptic();
                  setState(() {
                    _flipConfig = _flipConfig.copyWith(use24Hour: val);
                  });
                },
              ),
              Divider(height: 1, color: AppColors.borderMuted),
              SwitchListTile(
                activeTrackColor: AppColors.signalLime,
                activeThumbColor: AppColors.carbon,
                title: Text(
                  'Show Date Strip',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.carbon,
                  ),
                ),
                subtitle: Text(
                  'Keep off for maximum split-flap card scale',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: AppColors.terrain,
                  ),
                ),
                value: _flipConfig.showDate,
                onChanged: (val) {
                  StorageService.instance.triggerSelectionHaptic();
                  setState(() {
                    _flipConfig = _flipConfig.copyWith(showDate: val);
                  });
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _miniFlipChip(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Text(
        text,
        style: GoogleFonts.outfit(
          fontSize: 13,
          fontWeight: FontWeight.w900,
          color: fg,
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.outfit(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: AppColors.terrain,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _buildLiveFlipClockPreview() {
    final displayTime = _now.add(Duration(minutes: _flipDemoOffsetMinutes));
    final theme = _flipConfig.theme;
    final use24 = _flipConfig.use24Hour;
    final hour24 = displayTime.hour;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final hourStr = (use24 ? hour24 : hour12).toString().padLeft(2, '0');
    final minStr = displayTime.minute.toString().padLeft(2, '0');
    final ampm = hour24 >= 12 ? 'PM' : 'AM';

    return GestureDetector(
      onTap: () {
        StorageService.instance.triggerSelectionHaptic();
        setState(() => _flipDemoOffsetMinutes += 1);
      },
      child: Container(
        width: 184,
        height: 176,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.containerColor,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: theme.borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: AppColors.carbon.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            if (_flipConfig.showDate)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  _formatDate(displayTime, short: true).toUpperCase(),
                  style: GoogleFonts.outfit(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: theme.secondaryColor,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: _FlipCardTile(
                      value: hourStr,
                      tileColor: theme.tileColor,
                      borderColor: theme.borderColor,
                      textColor: theme.hourColor,
                      hingeColor: theme.hingeColor,
                      cornerLabel: use24 ? null : ampm,
                      cornerLabelColor: theme.secondaryColor,
                      fontSize: _flipConfig.showDate ? 42 : 48,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _FlipCardTile(
                      value: minStr,
                      tileColor: theme.tileColor,
                      borderColor: theme.borderColor,
                      textColor: theme.minuteColor,
                      hingeColor: theme.hingeColor,
                      fontSize: _flipConfig.showDate ? 42 : 48,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveClockPreview() {
    final theme = _config.theme;
    final accent = _config.effectiveAccentColor;
    final use24 = _config.use24Hour;
    final label = _labelController.text.trim().toUpperCase();
    final hasPill = label.isNotEmpty;
    final isMinimalTextOff = !hasPill && !_config.showDate;

    final hour24 = _now.hour;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final hourStr = use24
        ? hour24.toString().padLeft(2, '0')
        : (_config.layout == ClockLayoutStyle.stacked
            ? hour12.toString().padLeft(2, '0')
            : hour12.toString());
    final minStr = _now.minute.toString().padLeft(2, '0');
    final ampm = hour24 >= 12 ? 'PM' : 'AM';
    final dateStr = _formatDate(
      _now,
      short: _config.layout == ClockLayoutStyle.stacked,
      fullDay: _config.layout == ClockLayoutStyle.editorial,
    );

    final isSerif = _config.layout == ClockLayoutStyle.editorial;
    TextStyle clockStyle(double size, Color color) {
      if (isSerif) {
        return TextStyle(
          fontFamily: 'serif',
          fontSize: size,
          fontWeight: FontWeight.w700,
          color: color,
          height: 0.9,
          letterSpacing: -1.5,
        );
      }
      return TextStyle(
        fontFamily: 'sans-serif',
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: color,
        height: 0.86,
        letterSpacing: -2.5,
      );
    }

    return Container(
      width: 176,
      height: 176,
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: theme.borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.carbon.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (theme.isWallpaperBackdrop && _selectedBackdrop != null) ...[
            CachedNetworkImage(
              imageUrl: _selectedBackdrop!.phoneThumbnailUrl,
              cacheManager: AppCacheManager.instance,
              fit: BoxFit.cover,
            ),
            Container(color: Colors.black.withValues(alpha: 0.42)),
          ],
          Padding(
            padding: EdgeInsets.all(isMinimalTextOff ? 8 : 13),
            child: _buildPreviewLayoutBody(
              theme: theme,
              accent: accent,
              label: label,
              hasPill: hasPill,
              isMinimalTextOff: isMinimalTextOff,
              hourStr: hourStr,
              minStr: minStr,
              ampm: ampm,
              use24: use24,
              dateStr: dateStr,
              clockStyle: clockStyle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewLayoutBody({
    required ClockThemePreset theme,
    required Color accent,
    required String label,
    required bool hasPill,
    required bool isMinimalTextOff,
    required String hourStr,
    required String minStr,
    required String ampm,
    required bool use24,
    required String dateStr,
    required TextStyle Function(double size, Color color) clockStyle,
  }) {
    final pillWidget = hasPill
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(50),
            ),
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: accent,
                letterSpacing: 0.4,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          )
        : null;

    if (_config.layout == ClockLayoutStyle.stacked) {
      final double stackedSize = isMinimalTextOff
          ? 74
          : ((!hasPill || !_config.showDate) ? 64 : 56);

      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (hasPill || _config.showDate)
            Row(
              children: [
                ?pillWidget,
                if (_config.showDate)
                  Expanded(
                    child: Text(
                      dateStr,
                      textAlign: hasPill ? TextAlign.end : TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: theme.secondaryColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          const Spacer(),
          Text(hourStr, style: clockStyle(stackedSize, theme.primaryColor)),
          Text(minStr, style: clockStyle(stackedSize, accent)),
          const Spacer(),
        ],
      );
    }

    if (_config.layout == ClockLayoutStyle.editorial) {
      final double editorialSize = isMinimalTextOff
          ? (use24 ? 56 : 52)
          : ((!hasPill || !_config.showDate) ? 50 : 46);

      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_config.showDate) ...[
            Text(
              dateStr.toUpperCase(),
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: theme.secondaryColor,
                letterSpacing: 0.8,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$hourStr:$minStr',
              style: clockStyle(editorialSize, theme.primaryColor),
            ),
          ),
          if (hasPill || !use24) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ?pillWidget,
                if (!use24) ...[
                  if (pillWidget != null) const SizedBox(width: 6),
                  Text(
                    ampm,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: theme.secondaryColor,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      );
    }

    // Classic iOS Clean
    final double classicSize = isMinimalTextOff
        ? (use24 ? 58 : 54)
        : ((!hasPill || !_config.showDate) ? 52 : 48);

    return Column(
      crossAxisAlignment: isMinimalTextOff
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (hasPill || !use24) ...[
          Row(
            mainAxisAlignment: isMinimalTextOff
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              ?pillWidget,
              if (!use24) ...[
                if (pillWidget != null) const SizedBox(width: 8),
                Text(
                  ampm,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: theme.secondaryColor,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
        ],
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$hourStr:$minStr',
            style: clockStyle(classicSize, theme.primaryColor),
          ),
        ),
        if (_config.showDate) ...[
          const SizedBox(height: 6),
          Text(
            dateStr,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.secondaryColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  String _formatDate(
    DateTime dt, {
    bool short = false,
    bool fullDay = false,
  }) {
    const shortDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const fullDays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final day = fullDay ? fullDays[dt.weekday - 1] : shortDays[dt.weekday - 1];
    if (short) return '$day ${dt.day}';
    return '$day, ${months[dt.month - 1]} ${dt.day}';
  }
}

/// Mechanical split-flap card tile for the live Flip Clock Studio preview.
/// Animates a 3D vertical flip whenever [value] changes.
class _FlipCardTile extends StatefulWidget {
  final String value;
  final Color tileColor;
  final Color borderColor;
  final Color textColor;
  final Color hingeColor;
  final String? cornerLabel;
  final Color? cornerLabelColor;
  final double fontSize;

  const _FlipCardTile({
    required this.value,
    required this.tileColor,
    required this.borderColor,
    required this.textColor,
    required this.hingeColor,
    this.cornerLabel,
    this.cornerLabelColor,
    required this.fontSize,
  });

  @override
  State<_FlipCardTile> createState() => _FlipCardTileState();
}

class _FlipCardTileState extends State<_FlipCardTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late String _currentValue;
  late String _previousValue;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.value;
    _previousValue = widget.value;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void didUpdateWidget(covariant _FlipCardTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _currentValue) {
      _previousValue = _currentValue;
      _currentValue = widget.value;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildHalfDigit({
    required String text,
    required bool isTop,
    required double cardWidth,
    required double cardHeight,
    double shadeAlpha = 0.0,
  }) {
    return ClipRect(
      child: Align(
        alignment: isTop ? Alignment.topCenter : Alignment.bottomCenter,
        heightFactor: 0.5,
        child: SizedBox(
          width: cardWidth,
          height: cardHeight,
          child: Container(
            decoration: BoxDecoration(
              color: widget.tileColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: widget.borderColor, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Subtle top-half lighting sheen / bottom-half depth
                Column(
                  children: [
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.09),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.14),
                            ],
                          ),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
                Center(
                  child: Text(
                    text,
                    style: GoogleFonts.outfit(
                      fontSize: widget.fontSize,
                      fontWeight: FontWeight.w900,
                      color: widget.textColor,
                      height: 0.9,
                      letterSpacing: -2.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (widget.cornerLabel != null)
                  Positioned(
                    top: 8,
                    left: 10,
                    child: Text(
                      widget.cornerLabel!,
                      style: GoogleFonts.outfit(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: widget.cornerLabelColor ?? widget.textColor,
                      ),
                    ),
                  ),
                if (shadeAlpha > 0)
                  Container(color: Colors.black.withValues(alpha: shadeAlpha)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth;
        final cardHeight = constraints.maxHeight;

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final isAnimating = _controller.isAnimating;

            // Top static half shows the NEW value underneath while the old top folds away.
            // Bottom static half holds the OLD value until the new bottom flap settles over it.
            final topStaticValue = _currentValue;
            final bottomStaticValue =
                isAnimating ? _previousValue : _currentValue;

            // Top flap folds forward (0 -> +90 deg) during first half [0.0, 0.5]
            final topFlapProgress = (t / 0.5).clamp(0.0, 1.0);
            final topFlapAngle = topFlapProgress * (math.pi / 2);

            // Bottom flap unfolds down (-90 -> 0 deg) during second half [0.5, 1.0]
            final bottomFlapProgress = ((t - 0.5) / 0.5).clamp(0.0, 1.0);
            final bottomFlapAngle =
                (1.0 - bottomFlapProgress) * (-math.pi / 2);

            return Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  children: [
                    _buildHalfDigit(
                      text: topStaticValue,
                      isTop: true,
                      cardWidth: cardWidth,
                      cardHeight: cardHeight,
                    ),
                    _buildHalfDigit(
                      text: bottomStaticValue,
                      isTop: false,
                      cardWidth: cardWidth,
                      cardHeight: cardHeight,
                    ),
                  ],
                ),

                // Animated folding top flap (old digit -> center)
                if (isAnimating && t < 0.5)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: cardHeight / 2,
                    child: Transform(
                      alignment: Alignment.bottomCenter,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0022)
                        ..rotateX(topFlapAngle),
                      child: _buildHalfDigit(
                        text: _previousValue,
                        isTop: true,
                        cardWidth: cardWidth,
                        cardHeight: cardHeight,
                        shadeAlpha: topFlapProgress * 0.35,
                      ),
                    ),
                  ),

                // Animated unfolding bottom flap (center -> bottom, new digit)
                if (isAnimating && t >= 0.5)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: cardHeight / 2,
                    child: Transform(
                      alignment: Alignment.topCenter,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0022)
                        ..rotateX(bottomFlapAngle),
                      child: _buildHalfDigit(
                        text: _currentValue,
                        isTop: false,
                        cardWidth: cardWidth,
                        cardHeight: cardHeight,
                        shadeAlpha: (1.0 - bottomFlapProgress) * 0.25,
                      ),
                    ),
                  ),

                // Mechanical center split hinge + side pins
                Center(
                  child: Container(
                    height: 2.5,
                    color: widget.hingeColor,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(left: 2),
                    width: 4,
                    height: 11,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3A3C36),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(right: 2),
                    width: 4,
                    height: 11,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3A3C36),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
