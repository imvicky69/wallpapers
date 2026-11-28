import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/wallpaper_setter_service.dart';
import '../../../core/storage/app_cache_manager.dart';
import '../models/apple_pair_style_config.dart';
import '../models/wallpaper_model.dart';
import '../widgets/dominant_color_placeholder.dart';

enum _PreviewMode { split, lock, home }

/// Interactive Apple-style Lock + Blurred Home wallpaper studio.
/// Lets users customize blur strength, presets, home dim, and color tone
/// with a real-time dual-screen preview before applying both screens together.
class AppleStyleWallpaperScreen extends StatefulWidget {
  final WallpaperModel wallpaper;
  final File? localLockFile;

  const AppleStyleWallpaperScreen({
    super.key,
    required this.wallpaper,
    this.localLockFile,
  });

  static Future<bool?> open(
    BuildContext context, {
    required WallpaperModel wallpaper,
    File? localLockFile,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AppleStyleWallpaperScreen(
          wallpaper: wallpaper,
          localLockFile: localLockFile,
        ),
      ),
    );
  }

  @override
  State<AppleStyleWallpaperScreen> createState() =>
      _AppleStyleWallpaperScreenState();
}

class _AppleStyleWallpaperScreenState extends State<AppleStyleWallpaperScreen> {
  late ApplePairStyleConfig _config;
  _PreviewMode _previewMode = _PreviewMode.split;
  bool _showOverlays = true;
  bool _isApplying = false;
  String _applyingStep = '';

  @override
  void initState() {
    super.initState();
    _config = StorageService.instance.applePairStyleConfig;
  }

  void _updateConfig(ApplePairStyleConfig next) {
    setState(() {
      _config = next;
    });
  }

  void _selectPreset(AppleBlurPreset preset) {
    StorageService.instance.triggerSelectionHaptic();
    _updateConfig(
      ApplePairStyleConfig.fromPreset(preset, tone: _config.tone),
    );
  }

  void _resetStyle() {
    StorageService.instance.triggerHaptic();
    _updateConfig(const ApplePairStyleConfig());
  }

  Future<void> _handleApplyPair() async {
    if (_isApplying) return;
    StorageService.instance.triggerHaptic();

    setState(() {
      _isApplying = true;
      _applyingStep = 'Preparing wallpaper...';
    });

    try {
      await StorageService.instance.setApplePairStyleConfig(_config);

      final wp = widget.wallpaper;
      final targetUrl =
          wp.phoneUrl.isNotEmpty ? wp.phoneUrl : wp.phoneThumbnailUrl;

      final success = await WallpaperSetterService.applyApplePair(
        imageUrl: widget.localLockFile == null ? targetUrl : null,
        localLockFile: widget.localLockFile,
        config: _config,
        dominantColor: wp.dominantColorParsed,
        onStep: (step) {
          if (mounted) {
            setState(() => _applyingStep = step);
          }
        },
      );

      if (!mounted) return;
      setState(() {
        _isApplying = false;
        _applyingStep = '';
      });

      if (success) {
        StorageService.instance.triggerHeavyHaptic();
        _showSuccessDialog();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isApplying = false;
        _applyingStep = '';
      });
      _showErrorDialog(e.toString());
    }
  }

  void _showSuccessDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            decoration: BoxDecoration(
              color: AppColors.paper,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.carbon, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.carbon.withValues(alpha: 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.signalLime,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.carbon, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    size: 34,
                    color: AppColors.carbon,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Apple Pair Applied!',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.carbon,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Lock Screen set crisp & Home Screen matched with ${_config.blurStrength.round()}% blur.',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.terrain,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).pop(true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.carbon,
                      foregroundColor: AppColors.paper,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(50),
                      ),
                    ),
                    child: Text(
                      'DONE',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showErrorDialog(String error) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: AppColors.paper,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.error,
                  size: 40,
                ),
                const SizedBox(height: 14),
                Text(
                  'Failed to Apply Pair',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error,
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: AppColors.terrain,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('DISMISS'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.carbon,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildTopBar(),
            _buildModeToggle(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: _buildPreviewStage(),
              ),
            ),
            _buildControlsSheet(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildCircleButton(
            icon: Icons.close_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
          Column(
            children: [
              Text(
                'APPLE STYLE PAIR',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                'Crisp Lock • Blurred Home',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  color: AppColors.signalLime,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          _buildCircleButton(
            icon: _showOverlays
                ? Icons.visibility_rounded
                : Icons.visibility_off_rounded,
            onTap: () {
              StorageService.instance.triggerHaptic();
              setState(() => _showOverlays = !_showOverlays);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildModeToggle() {
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 2),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildModeChip('Split', _PreviewMode.split),
          _buildModeChip('Lock', _PreviewMode.lock),
          _buildModeChip('Home', _PreviewMode.home),
        ],
      ),
    );
  }

  Widget _buildModeChip(String label, _PreviewMode mode) {
    final selected = _previewMode == mode;
    return GestureDetector(
      onTap: () {
        if (_previewMode == mode) return;
        StorageService.instance.triggerSelectionHaptic();
        setState(() => _previewMode = mode);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.signalLime : Colors.transparent,
          borderRadius: BorderRadius.circular(50),
        ),
        child: Text(
          label.toUpperCase(),
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
            color: selected ? AppColors.carbon : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewStage() {
    switch (_previewMode) {
      case _PreviewMode.split:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 19.5,
                  child: GestureDetector(
                    onTap: () {
                      StorageService.instance.triggerSelectionHaptic();
                      setState(() => _previewMode = _PreviewMode.lock);
                    },
                    child: _buildLockPreviewCard(),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 19.5,
                  child: GestureDetector(
                    onTap: () {
                      StorageService.instance.triggerSelectionHaptic();
                      setState(() => _previewMode = _PreviewMode.home);
                    },
                    child: _buildHomePreviewCard(),
                  ),
                ),
              ),
            ),
          ],
        );
      case _PreviewMode.lock:
        return Center(
          child: AspectRatio(
            aspectRatio: 9 / 19.5,
            child: _buildLockPreviewCard(),
          ),
        );
      case _PreviewMode.home:
        return Center(
          child: AspectRatio(
            aspectRatio: 9 / 19.5,
            child: _buildHomePreviewCard(),
          ),
        );
    }
  }

  Widget _buildLockPreviewCard() {
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final clockSize = (w * 0.23).clamp(24.0, 56.0);
        final dateSize = (w * 0.065).clamp(8.5, 14.0);

        return _buildPhoneShell(
          badgeText: 'LOCK • SHARP',
          badgeAccent: Colors.white,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildBaseImage(),
              if (_showOverlays)
                Positioned(
                  top: w * 0.16,
                  left: 10,
                  right: 10,
                  child: Column(
                    children: [
                      Text(
                        _formatShortDate(now),
                        style: GoogleFonts.outfit(
                          fontSize: dateSize,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.92),
                          shadows: const [
                            Shadow(blurRadius: 8, color: Colors.black54),
                          ],
                        ),
                      ),
                      Text(
                        timeStr,
                        style: GoogleFonts.outfit(
                          fontSize: clockSize,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.0,
                          letterSpacing: -1.5,
                          shadows: const [
                            Shadow(blurRadius: 12, color: Colors.black54),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHomePreviewCard() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final sigma = _config.sigmaForWidth(w);
        final toneFilter = _config.colorFilterForTone();

        Widget imageLayer = _buildBaseImage();
        if (toneFilter != null) {
          imageLayer = ColorFiltered(colorFilter: toneFilter, child: imageLayer);
        }
        if (sigma > 0) {
          imageLayer = ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: ui.TileMode.clamp,
            ),
            child: imageLayer,
          );
        }

        return _buildPhoneShell(
          badgeText: 'HOME • ${_config.blurStrength.round()}%',
          badgeAccent: AppColors.signalLime,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(child: imageLayer),
              if (_config.tone == AppleHomeTone.tinted)
                Container(
                  color: widget.wallpaper.dominantColorParsed
                      .withValues(alpha: 0.24),
                ),
              if (_config.homeDim > 0)
                Container(
                  color: Colors.black.withValues(alpha: _config.homeDim),
                ),
              if (_showOverlays) _buildSimulatedHomeIcons(w),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPhoneShell({
    required Widget child,
    required String badgeText,
    required Color badgeAccent,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            Positioned(
              left: 0,
              right: 0,
              bottom: 8,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.carbon.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(50),
                    border: Border.all(
                      color: badgeAccent.withValues(alpha: 0.65),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    badgeText,
                    style: GoogleFonts.outfit(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: badgeAccent,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimulatedHomeIcons(double cardWidth) {
    final iconSize = (cardWidth * 0.14).clamp(16.0, 34.0);
    final gap = (cardWidth * 0.065).clamp(6.0, 14.0);
    final padH = cardWidth * 0.11;

    return Padding(
      padding: EdgeInsets.fromLTRB(padH, cardWidth * 0.18, padH, cardWidth * 0.16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Simulated app rows
          Column(
            children: List.generate(3, (row) {
              return Padding(
                padding: EdgeInsets.only(bottom: gap * 1.15),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(4, (col) {
                    return Column(
                      children: [
                        Container(
                          width: iconSize,
                          height: iconSize,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(iconSize * 0.28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.32),
                              width: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          width: iconSize * 0.72,
                          height: 3,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              );
            }),
          ),

          // Simulated bottom dock
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: gap * 0.9,
              vertical: gap * 0.55,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(iconSize * 0.5),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.24),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(4, (_) {
                return Container(
                  width: iconSize * 0.9,
                  height: iconSize * 0.9,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.34),
                    borderRadius: BorderRadius.circular(iconSize * 0.26),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBaseImage() {
    if (widget.localLockFile != null) {
      return Image.file(
        widget.localLockFile!,
        fit: BoxFit.cover,
      );
    }

    final wp = widget.wallpaper;
    final url = wp.phoneUrl.isNotEmpty ? wp.phoneUrl : wp.phoneThumbnailUrl;
    return CachedNetworkImage(
      imageUrl: url,
      cacheManager: AppCacheManager.instance,
      fit: BoxFit.cover,
      placeholder: (context, _) => DominantColorPlaceholder(
        color: wp.dominantColorParsed,
        borderRadius: BorderRadius.zero,
      ),
      errorWidget: (context, _, _) => Container(
        color: wp.dominantColorParsed,
        child: const Center(
          child: Icon(Icons.broken_image, color: Colors.white, size: 32),
        ),
      ),
    );
  }

  Widget _buildControlsSheet() {
    final activePreset = _config.matchingPreset;
    final maxSheetHeight = MediaQuery.of(context).size.height * 0.50;

    return Container(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: AppColors.borderMuted)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Presets Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'BLUR PRESET',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.terrain,
                      letterSpacing: 0.7,
                    ),
                  ),
                  GestureDetector(
                    onTap: _resetStyle,
                    child: Text(
                      'RESET',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.carbon,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: AppleBlurPreset.values.map((preset) {
                  final selected = activePreset == preset;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: preset == AppleBlurPreset.values.last ? 0 : 8,
                      ),
                      child: GestureDetector(
                        onTap: () => _selectPreset(preset),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.signalLime
                                : AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? AppColors.carbon
                                  : AppColors.borderMuted,
                              width: selected ? 1.4 : 1.0,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              preset.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.carbon,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 12),

              // Blur Strength Slider
              _buildSliderRow(
                icon: Icons.blur_on_rounded,
                label: 'Blur Strength',
                valueLabel: '${_config.blurStrength.round()}%',
                value: _config.blurStrength,
                min: 0.0,
                max: 100.0,
                onChanged: (val) =>
                    _updateConfig(_config.copyWith(blurStrength: val)),
              ),

              // Home Dim Slider
              _buildSliderRow(
                icon: Icons.brightness_6_rounded,
                label: 'Home Dim',
                valueLabel: '${(_config.homeDim * 100).round()}%',
                value: _config.homeDim,
                min: 0.0,
                max: 0.50,
                onChanged: (val) =>
                    _updateConfig(_config.copyWith(homeDim: val)),
              ),

              const SizedBox(height: 6),

              // Tone Chips
              Row(
                children: [
                  Text(
                    'TONE',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.terrain,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: AppleHomeTone.values.map((tone) {
                          final selected = _config.tone == tone;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: GestureDetector(
                              onTap: () {
                                StorageService.instance.triggerSelectionHaptic();
                                _updateConfig(_config.copyWith(tone: tone));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.carbon
                                      : AppColors.surfaceWhite,
                                  borderRadius: BorderRadius.circular(50),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.carbon
                                        : AppColors.borderMuted,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (tone == AppleHomeTone.tinted) ...[
                                      Container(
                                        width: 8,
                                        height: 8,
                                        margin: const EdgeInsets.only(right: 5),
                                        decoration: BoxDecoration(
                                          color: widget
                                              .wallpaper.dominantColorParsed,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: selected
                                                ? Colors.white
                                                : AppColors.carbon,
                                            width: 0.8,
                                          ),
                                        ),
                                      ),
                                    ],
                                    Text(
                                      tone.label,
                                      style: GoogleFonts.outfit(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? AppColors.paper
                                            : AppColors.carbon,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Apply CTA
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isApplying ? null : _handleApplyPair,
                  icon: _isApplying
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: AppColors.carbon,
                          ),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(
                    _isApplying
                        ? _applyingStep.toUpperCase()
                        : 'APPLY APPLE PAIR',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSliderRow({
    required IconData icon,
    required String label,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: AppColors.carbon),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.carbon,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderMuted),
              ),
              child: Text(
                valueLabel,
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.carbon,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.carbon,
            inactiveTrackColor: AppColors.borderMuted,
            thumbColor: AppColors.signalLime,
            overlayColor: AppColors.signalLime.withValues(alpha: 0.25),
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: IconButton(
        icon: Icon(icon, color: Colors.white, size: 20),
        onPressed: onTap,
      ),
    );
  }

  String _formatShortDate(DateTime dt) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${days[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}';
  }
}
