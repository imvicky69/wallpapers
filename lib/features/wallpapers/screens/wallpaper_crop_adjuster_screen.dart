import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/wallpaper_setter_service.dart';
import '../../../core/storage/app_cache_manager.dart';
import '../models/wallpaper_model.dart';
import 'apple_style_wallpaper_screen.dart';

/// Professional 4K Desktop Wallpaper Framing & Crop Adjuster Screen
/// Displays the full 16:9 desktop master, panoramic overview minimap,
/// edge-to-edge pan controls with zero black void, and zoom selector.
class WallpaperCropAdjusterScreen extends StatefulWidget {
  final WallpaperModel wallpaper;

  const WallpaperCropAdjusterScreen({
    super.key,
    required this.wallpaper,
  });

  static Future<void> open(BuildContext context, WallpaperModel wallpaper) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WallpaperCropAdjusterScreen(wallpaper: wallpaper),
      ),
    );
  }

  @override
  State<WallpaperCropAdjusterScreen> createState() => _WallpaperCropAdjusterScreenState();
}

class _WallpaperCropAdjusterScreenState extends State<WallpaperCropAdjusterScreen> {
  final GlobalKey _cropBoundaryKey = GlobalKey();

  double _zoom = 1.0;
  double _panX = 0.0;
  double _panY = 0.0;
  bool _isInitialized = false;

  bool _showClockOverlay = true;
  bool _isExporting = false;
  String _applyingStep = '';

  // Approximate desktop aspect ratio (16:9 = 1.7778)
  static const double _desktopAspectRatio = 16.0 / 9.0;
  // Modern phone aspect ratio (9:19.5 = 0.4615)
  static const double _phoneAspectRatio = 9.0 / 19.5;

  void _initCropPosition(double viewportWidth, double viewportHeight) {
    if (_isInitialized) return;

    final scaledHeight = viewportHeight * _zoom;
    final scaledWidth = scaledHeight * _desktopAspectRatio;
    final maxPanX = (scaledWidth - viewportWidth).clamp(0.0, double.infinity);

    // If the backend has verified phoneCropCoords, center on that coordinate
    final coords = widget.wallpaper.phoneCropCoords;
    if (coords != null && coords['x'] != null) {
      final cropX = (coords['x'] as num).toDouble();
      // Normalized ratio in desktop image (e.g. 572 / 1672 = 0.342)
      final ratio = cropX / 1672.0;
      _panX = (scaledWidth * ratio).clamp(0.0, maxPanX);
    } else {
      // Default center crop
      _panX = maxPanX / 2.0;
    }

    _panY = 0.0;
    _isInitialized = true;
  }

  void _onPanUpdate(DragUpdateDetails details, double viewportWidth, double viewportHeight) {
    final scaledHeight = viewportHeight * _zoom;
    final scaledWidth = scaledHeight * _desktopAspectRatio;
    final maxPanX = (scaledWidth - viewportWidth).clamp(0.0, double.infinity);
    final maxPanY = (scaledHeight - viewportHeight).clamp(0.0, double.infinity);

    setState(() {
      _panX = (_panX - details.delta.dx).clamp(0.0, maxPanX);
      _panY = (_panY - details.delta.dy).clamp(0.0, maxPanY);
    });
  }

  void _onZoomChanged(double newZoom, double viewportWidth, double viewportHeight) {
    final oldZoom = _zoom;
    final scaledHeight = viewportHeight * newZoom;
    final scaledWidth = scaledHeight * _desktopAspectRatio;
    final maxPanX = (scaledWidth - viewportWidth).clamp(0.0, double.infinity);
    final maxPanY = (scaledHeight - viewportHeight).clamp(0.0, double.infinity);

    setState(() {
      _zoom = newZoom.clamp(1.0, 3.0);
      // Re-center around previous focus
      _panX = (_panX * (newZoom / oldZoom)).clamp(0.0, maxPanX);
      _panY = (_panY * (newZoom / oldZoom)).clamp(0.0, maxPanY);
    });
  }

  void _resetFraming(double viewportWidth, double viewportHeight) {
    StorageService.instance.triggerHaptic();
    setState(() {
      _zoom = 1.0;
      _isInitialized = false;
      _initCropPosition(viewportWidth, viewportHeight);
    });
  }

  Future<File> _captureCroppedTempFile() async {
    // 1. Capture high-res Retina bitmap from the exact phone viewport
    final boundary = _cropBoundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) throw Exception('Viewport boundary not available');

    // 3.0 pixelRatio yields ultra-crisp Retina lockscreen resolution
    final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) throw Exception('Failed to encode image data');

    final Uint8List pngBytes = byteData.buffer.asUint8List();

    // 2. Save locally to temporary cache
    final tempDir = await getTemporaryDirectory();
    final tempFile = File(
      '${tempDir.path}/custom_crop_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await tempFile.writeAsBytes(pngBytes, flush: true);
    return tempFile;
  }

  Future<void> _captureAndApply(WallpaperTarget target) async {
    Navigator.of(context).pop(); // Close selection sheet
    setState(() {
      _isExporting = true;
      _applyingStep = 'Rendering custom crop...';
    });

    try {
      final tempFile = await _captureCroppedTempFile();

      setState(() {
        _applyingStep = 'Applying to ${target.label}...';
      });

      // 3. Set via native WallpaperManager
      final success = await WallpaperSetterService.applyLocalFile(
        file: tempFile,
        target: target,
      );

      if (!mounted) return;

      setState(() {
        _isExporting = false;
        _applyingStep = '';
      });

      if (success) {
        StorageService.instance.triggerHeavyHaptic();
        _showSuccessDialog(target);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _applyingStep = '';
      });

      _showErrorDialog(e.toString());
    }
  }

  Future<void> _captureAndOpenApplePair() async {
    Navigator.of(context).pop(); // Close selection sheet
    setState(() {
      _isExporting = true;
      _applyingStep = 'Rendering custom crop...';
    });

    File? tempFile;
    try {
      tempFile = await _captureCroppedTempFile();
      if (!mounted) return;

      setState(() {
        _isExporting = false;
        _applyingStep = '';
      });

      final applied = await AppleStyleWallpaperScreen.open(
        context,
        wallpaper: widget.wallpaper,
        localLockFile: tempFile,
      );

      if (applied == true && mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _applyingStep = '';
      });
      _showErrorDialog(e.toString());
    } finally {
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {}
      }
    }
  }

  void _showSuccessDialog(WallpaperTarget target) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            decoration: BoxDecoration(
              color: AppColors.paper,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.carbon, width: 1.5),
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
                  child: const Icon(Icons.check_rounded, size: 38, color: AppColors.carbon),
                ),
                const SizedBox(height: 20),
                Text(
                  'Custom Framing Applied!',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.carbon,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your custom crop is now active on ${target.label}.',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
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
                      Navigator.of(context).pop(); // Back to main view
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.carbon,
                      foregroundColor: AppColors.paper,
                      padding: const EdgeInsets.symmetric(vertical: 14),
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
                const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 40),
                const SizedBox(height: 14),
                Text(
                  'Crop Application Failed',
                  style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  error,
                  style: GoogleFonts.outfit(fontSize: 13, color: AppColors.terrain),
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

  void _showTargetSelector() {
    StorageService.instance.triggerHaptic();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.terrain.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Apply Custom Framing',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Select where to set your adjusted wallpaper:',
                  style: GoogleFonts.outfit(fontSize: 13, color: AppColors.terrain),
                ),
                const SizedBox(height: 16),
                _buildTargetOption(
                  icon: Icons.lock_rounded,
                  title: 'Lock Screen',
                  subtitle: 'Set with this custom framing on your lockscreen',
                  onTap: () => _captureAndApply(WallpaperTarget.lock),
                ),
                const SizedBox(height: 8),
                _buildTargetOption(
                  icon: Icons.home_rounded,
                  title: 'Home Screen',
                  subtitle: 'Set as your app grid background',
                  onTap: () => _captureAndApply(WallpaperTarget.home),
                ),
                const SizedBox(height: 8),
                _buildTargetOption(
                  icon: Icons.smartphone_rounded,
                  title: 'Both Screens',
                  subtitle: 'Apply across both screens',
                  onTap: () => _captureAndApply(WallpaperTarget.both),
                ),
                const SizedBox(height: 8),
                _buildTargetOption(
                  icon: Icons.auto_awesome_rounded,
                  title: 'Apple Style (Lock + Blur Home)',
                  subtitle: 'Sharp lockscreen + customizable blurred home screen',
                  badge: 'PAIR',
                  onTap: _captureAndOpenApplePair,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTargetOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    String? badge,
  }) {
    return InkWell(
      onTap: () {
        StorageService.instance.triggerHaptic();
        onTap();
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: badge != null
              ? AppColors.signalLime.withValues(alpha: 0.16)
              : AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: badge != null ? AppColors.carbon : AppColors.borderMuted,
            width: badge != null ? 1.3 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: badge != null ? AppColors.signalLime : AppColors.paper,
                shape: BoxShape.circle,
                border: Border.all(
                  color: badge != null ? AppColors.carbon : AppColors.borderMuted,
                ),
              ),
              child: Icon(icon, color: AppColors.carbon, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.carbon,
                          ),
                        ),
                      ),
                      if (badge != null) ...[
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
                            badge,
                            style: GoogleFonts.outfit(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              color: AppColors.carbon,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: GoogleFonts.outfit(fontSize: 11, color: AppColors.terrain)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.terrain),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktopUrl = widget.wallpaper.fullDesktopUrl;
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final dateStr = _formatDate(now);

    return Scaffold(
      backgroundColor: AppColors.carbon,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Viewport dimensions proportional to device height
            final viewportHeight = (constraints.maxHeight - 230).clamp(280.0, 480.0);
            final viewportWidth = viewportHeight * _phoneAspectRatio;

            _initCropPosition(viewportWidth, viewportHeight);

            final scaledHeight = viewportHeight * _zoom;
            final scaledWidth = scaledHeight * _desktopAspectRatio;
            final maxPanX = (scaledWidth - viewportWidth).clamp(0.0, double.infinity);

            // Minimap dimensions (full 16:9 desktop overview)
            const minimapWidth = 240.0;
            const minimapHeight = minimapWidth / _desktopAspectRatio; // 135px

            final boxW = ((viewportWidth / scaledWidth) * minimapWidth).clamp(18.0, minimapWidth);
            final boxLeft = maxPanX > 0
                ? ((_panX / maxPanX) * (minimapWidth - boxW)).clamp(0.0, minimapWidth - boxW)
                : 0.0;

            return Column(
              children: [
                // 1. Top Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                            'ADJUST FRAMING',
                            style: GoogleFonts.outfit(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            '4K Desktop Master (16:9)',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              color: AppColors.signalLime,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      _buildCircleButton(
                        icon: _showClockOverlay
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        onTap: () {
                          StorageService.instance.triggerHaptic();
                          setState(() {
                            _showClockOverlay = !_showClockOverlay;
                          });
                        },
                      ),
                    ],
                  ),
                ),

                // 2. Main Phone Viewport (Zero Black Void, Bound Pan)
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onPanUpdate: (details) => _onPanUpdate(details, viewportWidth, viewportHeight),
                      child: Container(
                        width: viewportWidth,
                        height: viewportHeight,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.4),
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.6),
                              blurRadius: 28,
                              spreadRadius: 6,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Viewport bitmap capture
                              RepaintBoundary(
                                key: _cropBoundaryKey,
                                child: Stack(
                                  children: [
                                    Positioned(
                                      left: -_panX,
                                      top: -_panY,
                                      width: scaledWidth,
                                      height: scaledHeight,
                                      child: CachedNetworkImage(
                                        imageUrl: desktopUrl,
                                        cacheManager: AppCacheManager.instance,
                                        fit: BoxFit.fill,
                                        placeholder: (_, _) => Container(
                                          color: widget.wallpaper.dominantColorParsed,
                                          child: const Center(
                                            child: CircularProgressIndicator(color: AppColors.signalLime),
                                          ),
                                        ),
                                        errorWidget: (_, _, _) => Container(
                                          color: widget.wallpaper.dominantColorParsed,
                                          child: const Center(
                                            child: Icon(Icons.broken_image, color: Colors.white, size: 40),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Simulated Lockscreen Clock Overlay
                              if (_showClockOverlay)
                                IgnorePointer(
                                  child: Positioned(
                                    top: 36,
                                    left: 16,
                                    right: 16,
                                    child: Column(
                                      children: [
                                        Text(
                                          dateStr,
                                          style: GoogleFonts.outfit(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white.withValues(alpha: 0.95),
                                            shadows: const [
                                              Shadow(blurRadius: 8, color: Colors.black87),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          timeStr,
                                          style: GoogleFonts.outfit(
                                            fontSize: 60,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                            height: 1.0,
                                            letterSpacing: -2,
                                            shadows: const [
                                              Shadow(blurRadius: 14, color: Colors.black87),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // 3. Panoramic 4K Desktop Minimap Overview Strip
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.panorama_rounded, size: 13, color: AppColors.signalLime),
                        const SizedBox(width: 5),
                        Text(
                          '4K DESKTOP OVERVIEW (PAN CROP WINDOW)',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white70,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onHorizontalDragUpdate: (details) {
                        final dx = details.delta.dx;
                        final deltaRatio = dx / minimapWidth;
                        final newPanX = (_panX + deltaRatio * maxPanX).clamp(0.0, maxPanX);
                        setState(() {
                          _panX = newPanX;
                        });
                      },
                      onTapDown: (details) {
                        final localX = details.localPosition.dx;
                        final ratio = (localX / minimapWidth).clamp(0.0, 1.0);
                        setState(() {
                          _panX = (ratio * maxPanX).clamp(0.0, maxPanX);
                        });
                      },
                      child: Container(
                        width: minimapWidth,
                        height: minimapHeight,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white30, width: 1.2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: Stack(
                            children: [
                              // Full 16:9 desktop master
                              CachedNetworkImage(
                                imageUrl: desktopUrl,
                                cacheManager: AppCacheManager.instance,
                                width: minimapWidth,
                                height: minimapHeight,
                                fit: BoxFit.cover,
                              ),

                              // Dark overlay for unselected region
                              Container(
                                color: Colors.black.withValues(alpha: 0.35),
                              ),

                              // Active Phone Crop Window Indicator
                              Positioned(
                                left: boxLeft,
                                top: 0,
                                bottom: 0,
                                width: boxW,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.transparent,
                                    border: Border.all(
                                      color: AppColors.signalLime,
                                      width: 2.4,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.signalLime.withValues(alpha: 0.4),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // 4. Zoom Controls & Precision Slider
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.zoom_out_rounded, color: Colors.white70, size: 20),
                          onPressed: () {
                            if (_zoom > 1.0) {
                              _onZoomChanged((_zoom - 0.2).clamp(1.0, 3.0), viewportWidth, viewportHeight);
                            }
                          },
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: AppColors.signalLime,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: AppColors.signalLime,
                              overlayColor: AppColors.signalLime.withValues(alpha: 0.2),
                              trackHeight: 3,
                            ),
                            child: Slider(
                              value: _zoom,
                              min: 1.0,
                              max: 3.0,
                              onChanged: (val) => _onZoomChanged(val, viewportWidth, viewportHeight),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.zoom_in_rounded, color: Colors.white70, size: 20),
                          onPressed: () {
                            if (_zoom < 3.0) {
                              _onZoomChanged((_zoom + 0.2).clamp(1.0, 3.0), viewportWidth, viewportHeight);
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${(_zoom * 100).toInt()}%',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.signalLime,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          icon: const Icon(Icons.restart_alt_rounded, color: Colors.white70, size: 20),
                          tooltip: 'Reset Framing',
                          onPressed: () => _resetFraming(viewportWidth, viewportHeight),
                        ),
                      ],
                    ),
                  ),
                ),

                // 5. Bottom Action Button
                Padding(
                  padding: const EdgeInsets.only(left: 24, right: 24, bottom: 18, top: 4),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isExporting ? null : _showTargetSelector,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.signalLime,
                        foregroundColor: AppColors.carbon,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(50),
                          side: const BorderSide(color: AppColors.carbon, width: 1.5),
                        ),
                      ),
                      icon: _isExporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.carbon),
                            )
                          : const Icon(Icons.crop_free_rounded, size: 20),
                      label: Text(
                        _isExporting ? _applyingStep.toUpperCase() : 'APPLY THIS FRAMING',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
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
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: IconButton(
        icon: Icon(icon, color: Colors.white, size: 20),
        onPressed: onTap,
      ),
    );
  }

  String _formatDate(DateTime dt) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    final dayName = days[dt.weekday - 1];
    final monthName = months[dt.month - 1];
    return '$dayName, $monthName ${dt.day}';
  }
}
