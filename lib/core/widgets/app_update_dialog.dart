import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_colors.dart';
import '../models/app_remote_config.dart';
import '../services/storage_service.dart';

/// Clean, theme-matched update details dialog for Xweet Wallpapers
/// supporting both optional and force-update flows.
class AppUpdateDialog extends StatelessWidget {
  final AppRemoteConfig config;
  final bool isForce;

  const AppUpdateDialog({
    super.key,
    required this.config,
    required this.isForce,
  });

  static Future<void> show({
    required BuildContext context,
    required AppRemoteConfig config,
    required bool isForce,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: !isForce,
      builder: (_) => AppUpdateDialog(
        config: config,
        isForce: isForce,
      ),
    );
  }

  Future<void> _openStoreUrl(BuildContext context) async {
    StorageService.instance.triggerHeavyHaptic();
    final uri = Uri.tryParse(config.update.storeUrl);
    if (uri == null) return;
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open update page')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = config.update;
    final hasChangelog = update.changelog.isNotEmpty;

    return PopScope(
      canPop: !isForce,
      child: AlertDialog(
        backgroundColor: AppColors.surfaceWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: AppColors.carbon, width: 1.4),
        ),
        contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: isForce
                      ? AppColors.warning.withValues(alpha: 0.25)
                      : AppColors.signalLime,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.carbon, width: 1.4),
                ),
                child: Icon(
                  isForce
                      ? Icons.system_update_rounded
                      : Icons.auto_awesome_rounded,
                  size: 26,
                  color: AppColors.carbon,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                decoration: BoxDecoration(
                  color: isForce
                      ? AppColors.warning.withValues(alpha: 0.22)
                      : AppColors.signalLime,
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: AppColors.carbon, width: 1),
                ),
                child: Text(
                  isForce ? 'UPDATE REQUIRED' : 'UPDATE AVAILABLE',
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.carbon,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${update.title} v${update.latestVersion}',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.carbon,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isForce
                    ? 'Please update to the latest version to continue.'
                    : 'A fresh release is ready with new improvements.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.terrain,
                  height: 1.35,
                ),
              ),
              if (hasChangelog) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.borderMuted),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "WHAT'S NEW",
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.terrain,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...update.changelog.map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 6),
                                width: 5,
                                height: 5,
                                decoration: const BoxDecoration(
                                  color: AppColors.carbon,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  line,
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.carbon,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (isForce)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('wp_app_update_now_button'),
                    onPressed: () => _openStoreUrl(context),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('UPDATE NOW'),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('wp_app_update_later_button'),
                        onPressed: () {
                          StorageService.instance.triggerSelectionHaptic();
                          Navigator.of(context).pop();
                        },
                        child: const Text('LATER'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        key: const ValueKey('wp_app_update_now_button'),
                        onPressed: () => _openStoreUrl(context),
                        child: const Text('UPDATE'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
