import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

class FavoriteFeedback {
  FavoriteFeedback._();

  /// Shows a tactile floating toast when favoriting / unfavoriting
  static void show(BuildContext context, {required bool isAdded, required String title}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        margin: const EdgeInsets.only(bottom: 24, left: 20, right: 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        backgroundColor: AppColors.carbon,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isAdded ? const Color(0xFFFF3B30) : AppColors.borderMuted,
            width: 1.2,
          ),
        ),
        duration: const Duration(milliseconds: 1800),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isAdded
                    ? const Color(0xFFFF3B30).withValues(alpha: 0.2)
                    : AppColors.terrain.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isAdded ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isAdded ? const Color(0xFFFF3B30) : AppColors.paper,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAdded ? 'Added to Favorites' : 'Removed from Favorites',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.paper,
                    ),
                  ),
                  if (title.isNotEmpty)
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.paper.withValues(alpha: 0.7),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
