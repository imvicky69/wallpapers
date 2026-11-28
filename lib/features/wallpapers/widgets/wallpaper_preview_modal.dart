import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/wallpaper_setter_service.dart';
import '../../../core/storage/app_cache_manager.dart';
import '../../../core/widgets/favorite_feedback.dart';
import '../models/wallpaper_model.dart';
import '../screens/apple_style_wallpaper_screen.dart';
import '../screens/wallpaper_crop_adjuster_screen.dart';
import 'dominant_color_placeholder.dart';

/// Fullscreen lockscreen preview sheet with instant direct wallpaper application,
/// zero-redownload smart caching, and prominent celebratory success feedback.
class WallpaperPreviewModal extends StatefulWidget {
  final WallpaperModel wallpaper;

  const WallpaperPreviewModal({
    super.key,
    required this.wallpaper,
  });

  static void show(BuildContext context, WallpaperModel wallpaper) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WallpaperPreviewModal(wallpaper: wallpaper),
    );
  }

  @override
  State<WallpaperPreviewModal> createState() => _WallpaperPreviewModalState();
}

class _WallpaperPreviewModalState extends State<WallpaperPreviewModal> {
  bool _showLockscreenOverlay = true;
  bool _isApplying = false;
  bool _isSyncingWidget = false;
  bool _showPinPrompt = false;
  String? _widgetBannerText;
  Timer? _widgetBannerTimer;
  String _applyingStep = '';

  @override
  void dispose() {
    _widgetBannerTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleSendToWidget() async {
    if (_isSyncingWidget) return;
    StorageService.instance.triggerHaptic();
    setState(() {
      _isSyncingWidget = true;
    });

    try {
      await HomeWidgetService.instance.syncWallpaperToWidget(widget.wallpaper);
      final installedCount =
          await HomeWidgetService.instance.getInstalledWidgetCount();
      final pinSupported = await HomeWidgetService.instance.isPinSupported();

      if (!mounted) return;
      StorageService.instance.triggerHeavyHaptic();
      _showWidgetBanner(
        installedCount > 0
            ? 'Updated on your Home Screen widget'
            : 'Synced for Home Screen widget',
        showPin: installedCount == 0 && pinSupported,
      );
    } catch (_) {
      if (!mounted) return;
      _showWidgetBanner('Could not sync to widget');
    } finally {
      if (mounted) {
        setState(() {
          _isSyncingWidget = false;
        });
      }
    }
  }

  void _showWidgetBanner(String message, {bool showPin = false}) {
    _widgetBannerTimer?.cancel();
    setState(() {
      _widgetBannerText = message;
      _showPinPrompt = showPin;
    });
    _widgetBannerTimer = Timer(const Duration(milliseconds: 3000), () {
      if (mounted) {
        setState(() {
          _widgetBannerText = null;
          _showPinPrompt = false;
        });
      }
    });
  }

  Future<void> _handleApply(WallpaperTarget target) async {
    Navigator.of(context).pop(); // Close selection dialog

    setState(() {
      _isApplying = true;
      _applyingStep = 'Applying to ${target.label}...';
    });

    try {
      final targetUrl = widget.wallpaper.phoneUrl.isNotEmpty
          ? widget.wallpaper.phoneUrl
          : widget.wallpaper.phoneThumbnailUrl;

      final success = await WallpaperSetterService.applyWallpaper(
        imageUrl: targetUrl,
        target: target,
      );

      if (!mounted) return;

      setState(() {
        _isApplying = false;
        _applyingStep = '';
      });

      if (success) {
        StorageService.instance.triggerHeavyHaptic();
        // Show prominent celebratory in-modal dialog
        _showSuccessDialog(target);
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

  void _showSuccessDialog(WallpaperTarget target) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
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
                  color: AppColors.carbon.withValues(alpha: 0.15),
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
                    Icons.check_rounded,
                    size: 38,
                    color: AppColors.carbon,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Wallpaper Applied!',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.carbon,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Successfully set to your ${target.label}.',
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
                    onPressed: () => Navigator.of(ctx).pop(),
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
                const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 40),
                const SizedBox(height: 14),
                Text(
                  'Failed to Set Wallpaper',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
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

  void _showApplyDialog() {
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
                  'Set Wallpaper',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose where you would like to apply this wallpaper:',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: AppColors.terrain,
                  ),
                ),
                const SizedBox(height: 16),
                _buildApplyOption(
                  icon: Icons.lock_rounded,
                  title: 'Lock Screen',
                  subtitle: 'Optimized for high-resolution 1290x2796 lockscreen display',
                  onTap: () => _handleApply(WallpaperTarget.lock),
                ),
                const SizedBox(height: 8),
                _buildApplyOption(
                  icon: Icons.home_rounded,
                  title: 'Home Screen',
                  subtitle: 'Set directly as your application grid background',
                  onTap: () => _handleApply(WallpaperTarget.home),
                ),
                const SizedBox(height: 8),
                _buildApplyOption(
                  icon: Icons.smartphone_rounded,
                  title: 'Both Screens',
                  subtitle: 'Apply across both home and lockscreen simultaneously',
                  onTap: () => _handleApply(WallpaperTarget.both),
                ),
                const SizedBox(height: 8),
                _buildApplyOption(
                  icon: Icons.auto_awesome_rounded,
                  title: 'Apple Style (Lock + Blur Home)',
                  subtitle: 'Sharp lockscreen + customizable blurred home screen',
                  badge: 'PAIR',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    AppleStyleWallpaperScreen.open(
                      context,
                      wallpaper: widget.wallpaper,
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildApplyOption({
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
              width: 42,
              height: 42,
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
                  Text(
                    subtitle,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: AppColors.terrain,
                    ),
                  ),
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
    final wp = widget.wallpaper;
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final dateStr = _formatDate(now);

    return Container(
      height: MediaQuery.of(context).size.height * 0.94,
      decoration: const BoxDecoration(
        color: AppColors.carbon,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Lossless Full Phone Master WebP with AppCacheManager
          Hero(
            tag: 'wallpaper_${wp.id}',
            child: CachedNetworkImage(
              imageUrl: wp.phoneUrl.isNotEmpty ? wp.phoneUrl : wp.phoneThumbnailUrl,
              cacheManager: AppCacheManager.instance,
              fit: BoxFit.cover,
              placeholder: (context, url) => DominantColorPlaceholder(
                color: wp.dominantColorParsed,
                borderRadius: BorderRadius.zero,
              ),
              errorWidget: (context, url, error) => Container(
                color: wp.dominantColorParsed,
                child: const Center(
                  child: Icon(Icons.broken_image, color: Colors.white, size: 40),
                ),
              ),
            ),
          ),

          // 2. Simulated Lockscreen Clock & Date Overlay
          if (_showLockscreenOverlay)
            Positioned(
              top: 50,
              left: 20,
              right: 20,
              child: Column(
                children: [
                  Text(
                    dateStr,
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.9),
                      shadows: const [Shadow(blurRadius: 10, color: Colors.black54)],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeStr,
                    style: GoogleFonts.outfit(
                      fontSize: 76,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.0,
                      letterSpacing: -2,
                      shadows: const [Shadow(blurRadius: 16, color: Colors.black54)],
                    ),
                  ),
                ],
              ),
            ),

          // 3. Top Control Bar (Close, Favorite & Simulation Toggle)
          Positioned(
            top: 14,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildCircleButton(
                  icon: Icons.close_rounded,
                  onTap: () => Navigator.of(context).pop(),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ValueListenableBuilder<Set<String>>(
                      valueListenable: StorageService.instance.favoritesNotifier,
                      builder: (context, favorites, _) {
                        final isFav = favorites.contains(wp.id);
                        return _buildCircleButton(
                          icon: isFav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          iconColor: isFav ? const Color(0xFFFF3B30) : Colors.white,
                          backgroundColor: isFav
                              ? AppColors.surfaceWhite
                              : AppColors.carbon.withValues(alpha: 0.55),
                          border: isFav
                              ? Border.all(color: const Color(0xFFFF3B30), width: 1.2)
                              : null,
                          onTap: () async {
                            final added =
                                await StorageService.instance.toggleFavorite(wp.id);
                            if (context.mounted) {
                              FavoriteFeedback.show(
                                context,
                                isAdded: added,
                                title: wp.title,
                              );
                            }
                          },
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    _buildCircleButton(
                      icon: _isSyncingWidget
                          ? Icons.hourglass_top_rounded
                          : Icons.widgets_rounded,
                      onTap: _handleSendToWidget,
                    ),
                    const SizedBox(width: 10),
                    _buildCircleButton(
                      icon: _showLockscreenOverlay
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      onTap: () {
                        StorageService.instance.triggerHaptic();
                        setState(() {
                          _showLockscreenOverlay = !_showLockscreenOverlay;
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 3b. In-Modal Home Widget Feedback Banner
          if (_widgetBannerText != null)
            Positioned(
              top: 70,
              left: 20,
              right: 20,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.carbon.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.signalLime,
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.widgets_rounded,
                        color: AppColors.signalLime,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _widgetBannerText!,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.paper,
                          ),
                        ),
                      ),
                      if (_showPinPrompt) ...[
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: () async {
                            StorageService.instance.triggerSelectionHaptic();
                            await HomeWidgetService.instance.requestPinWidget();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.signalLime,
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: Text(
                              'ADD WIDGET',
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.carbon,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

          // 4. Bottom Info Sheet & Direct Apply Action
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                color: AppColors.paper.withValues(alpha: 0.96),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(top: BorderSide(color: AppColors.borderMuted)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                wp.title,
                                style: GoogleFonts.outfit(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.carbon,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'by ${wp.authorName} • ${wp.category}',
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.terrain,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Palette Swatches
                        if (wp.palette.isNotEmpty)
                          Row(
                            children: wp.palette.take(3).map((hex) {
                              final c = WallpaperModel.parseHexColor(
                                hex,
                                fallback: AppColors.carbon,
                              );
                              return Container(
                                margin: const EdgeInsets.only(left: 6),
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.carbon, width: 1),
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Custom Framing Button (if 4K Desktop version exists)
                    if (wp.canAdjustCrop) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            StorageService.instance.triggerHaptic();
                            Navigator.of(context).pop();
                            WallpaperCropAdjusterScreen.open(context, wp);
                          },
                          icon: const Icon(Icons.crop_rotate_rounded, size: 18),
                          label: Text(
                            'ADJUST CROP (4K DESKTOP)',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.carbon,
                            side: const BorderSide(color: AppColors.carbon, width: 1.4),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(50),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Primary Direct Apply Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isApplying ? null : _showApplyDialog,
                        icon: _isApplying
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: AppColors.carbon,
                                ),
                              )
                            : const Icon(Icons.wallpaper_rounded, size: 18),
                        label: Text(
                          _isApplying
                              ? _applyingStep.toUpperCase()
                              : 'APPLY WALLPAPER',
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
          ),
        ],
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    required VoidCallback onTap,
    Color? iconColor,
    Color? backgroundColor,
    Border? border,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.carbon.withValues(alpha: 0.55),
        shape: BoxShape.circle,
        border: border ?? Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: IconButton(
        icon: Icon(icon, color: iconColor ?? Colors.white, size: 20),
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
