import 'dart:io';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/wallpaper_setter_service.dart';
import '../../../core/storage/app_cache_manager.dart';
import '../models/wallpaper_model.dart';

/// Interactive high-resolution wallpaper framing and crop adjuster screen
/// Allows moving the crop across the full 4K desktop master, zoom scaling, and direct application.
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
  final TransformationController _transformController = TransformationController();

  double _currentZoom = 1.0;
  bool _showClockOverlay = true;
  bool _isExporting = false;
  String _applyingStep = '';

  @override
  void initState() {
    super.initState();
    _transformController.addListener(_onTransformationChanged);
  }

  @override
  void dispose() {
    _transformController.removeListener(_onTransformationChanged);
    _transformController.dispose();
    super.dispose();
  }

  void _onTransformationChanged() {
    final scale = _transformController.value.getMaxScaleOnAxis();
    if ((scale - _currentZoom).abs() > 0.05) {
      setState(() {
        _currentZoom = scale.clamp(1.0, 3.5);
      });
    }
  }

  void _onZoomSliderChanged(double newZoom) {
    setState(() {
      _currentZoom = newZoom;
    });

    _transformController.value = Matrix4.diagonal3Values(newZoom, newZoom, 1.0);
  }

  void _resetFraming() {
    HapticFeedback.lightImpact();
    setState(() {
      _currentZoom = 1.0;
    });
    _transformController.value = Matrix4.identity();
  }

  Future<void> _captureAndApply(WallpaperTarget target) async {
    Navigator.of(context).pop(); // Close selection sheet
    setState(() {
      _isExporting = true;
      _applyingStep = 'Rendering custom crop...';
    });

    try {
      // 1. Capture high-res Retina bitmap from the exact phone viewport
      final boundary = _cropBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw Exception('Viewport boundary not available');

      // 3.0 pixelRatio yields ultra-crisp Retina lockscreen resolution
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('Failed to encode image data');

      final Uint8List pngBytes = byteData.buffer.asUint8List();

      // 2. Save locally to temporary cache
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/custom_crop_${DateTime.now().millisecondsSinceEpoch}.png');
      await tempFile.writeAsBytes(pngBytes, flush: true);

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
        HapticFeedback.heavyImpact();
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
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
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
                const SizedBox(height: 18),
                Text(
                  'Apply Custom Framing',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Select where to set your adjusted wallpaper:',
                  style: GoogleFonts.outfit(fontSize: 13, color: AppColors.terrain),
                ),
                const SizedBox(height: 20),
                _buildTargetOption(
                  icon: Icons.lock_rounded,
                  title: 'Lock Screen',
                  subtitle: 'Set with this custom framing on your lockscreen',
                  onTap: () => _captureAndApply(WallpaperTarget.lock),
                ),
                const SizedBox(height: 10),
                _buildTargetOption(
                  icon: Icons.home_rounded,
                  title: 'Home Screen',
                  subtitle: 'Set as your app grid background',
                  onTap: () => _captureAndApply(WallpaperTarget.home),
                ),
                const SizedBox(height: 10),
                _buildTargetOption(
                  icon: Icons.smartphone_rounded,
                  title: 'Both Screens',
                  subtitle: 'Apply across both screens',
                  onTap: () => _captureAndApply(WallpaperTarget.both),
                ),
                const SizedBox(height: 16),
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
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderMuted, width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.paper,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderMuted),
              ),
              child: Icon(icon, color: AppColors.carbon, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.carbon,
                    ),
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
        child: Column(
          children: [
            // 1. Top Header Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                        'Pan & Zoom to position',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                  _buildCircleButton(
                    icon: _showClockOverlay
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _showClockOverlay = !_showClockOverlay;
                      });
                    },
                  ),
                ],
              ),
            ),

            // 2. Interactive Phone Viewport (9:19.5 aspect ratio)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
                  child: AspectRatio(
                    aspectRatio: 9 / 19.5,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                          width: 2.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 24,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // RepaintBoundary capturing the exact cropped viewport
                            RepaintBoundary(
                              key: _cropBoundaryKey,
                              child: InteractiveViewer(
                                transformationController: _transformController,
                                minScale: 1.0,
                                maxScale: 3.5,
                                boundaryMargin: const EdgeInsets.all(double.infinity),
                                clipBehavior: Clip.none,
                                child: CachedNetworkImage(
                                  imageUrl: desktopUrl,
                                  cacheManager: AppCacheManager.instance,
                                  fit: BoxFit.cover,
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
                            ),

                            // Simulated Lockscreen Clock & Date Overlay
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
                                          color: Colors.white.withValues(alpha: 0.9),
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
            ),

            // 3. Zoom Controls & Precision Slider
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.zoom_out_rounded, color: Colors.white70, size: 20),
                      onPressed: () {
                        if (_currentZoom > 1.0) {
                          _onZoomSliderChanged((_currentZoom - 0.2).clamp(1.0, 3.5));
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
                          value: _currentZoom,
                          min: 1.0,
                          max: 3.5,
                          onChanged: _onZoomSliderChanged,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.zoom_in_rounded, color: Colors.white70, size: 20),
                      onPressed: () {
                        if (_currentZoom < 3.5) {
                          _onZoomSliderChanged((_currentZoom + 0.2).clamp(1.0, 3.5));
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
                        '${(_currentZoom * 100).toInt()}%',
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
                      onPressed: _resetFraming,
                    ),
                  ],
                ),
              ),
            ),

            // 4. Bottom Action Bar
            Padding(
              padding: const EdgeInsets.only(left: 24, right: 24, bottom: 20, top: 4),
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
