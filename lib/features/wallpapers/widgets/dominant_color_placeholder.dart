import 'package:flutter/material.dart';

/// Instant zero-latency placeholder that displays the wallpaper's dominant color
/// with an elegant subtle gradient, preventing any white flashes or layout shifts
/// while the image bytes are streamed from the edge CDN.
class DominantColorPlaceholder extends StatelessWidget {
  final Color color;
  final BorderRadius? borderRadius;

  const DominantColorPlaceholder({
    super.key,
    required this.color,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: borderRadius ?? BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color,
            color.withValues(alpha: 0.85),
            color.withValues(alpha: 0.65),
          ],
        ),
      ),
    );
  }
}
