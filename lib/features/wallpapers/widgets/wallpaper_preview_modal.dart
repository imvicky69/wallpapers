import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../models/wallpaper_model.dart';
import 'dominant_color_placeholder.dart';

/// Fullscreen lockscreen preview sheet streaming lossless 1290x2796 Master WebP from CDN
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
          // 1. Lossless Full Phone Master WebP
          Hero(
            tag: 'wallpaper_${wp.id}',
            child: CachedNetworkImage(
              imageUrl: wp.phoneUrl.isNotEmpty ? wp.phoneUrl : wp.phoneThumbnailUrl,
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

          // 3. Top Control Bar (Close & Simulation Toggle)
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
                _buildCircleButton(
                  icon: _showLockscreenOverlay
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _showLockscreenOverlay = !_showLockscreenOverlay;
                    });
                  },
                ),
              ],
            ),
          ),

          // 4. Bottom Info Sheet & Actions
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

                    // Primary CTA
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.carbon,
                              content: Text(
                                'Retina phone master ready from CDN edge!',
                                style: GoogleFonts.outfit(color: AppColors.paper),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.wallpaper_rounded, size: 18),
                        label: Text(
                          'RETINA LOCKSCREEN READY',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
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
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.carbon.withValues(alpha: 0.55),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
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
