import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/wallpapers/models/apple_pair_style_config.dart';

/// Renders a blurred, tone-adjusted, and optionally dimmed Home Screen
/// wallpaper image from a source image file using offscreen `dart:ui` canvas.
class WallpaperBlurService {
  WallpaperBlurService._();

  static const String _tempFilePrefix = 'apple_home_';

  /// Generates a rendered Home Screen PNG file matching [config].
  ///
  /// Uses [TileMode.clamp] on Gaussian blur to avoid edge transparency artifacts
  /// and caps decode width so heavy blurs render quickly with low memory usage.
  static Future<File> renderHomeWallpaper({
    required File sourceFile,
    required ApplePairStyleConfig config,
    Color? dominantColor,
    Directory? outputDirectory,
  }) async {
    if (!await sourceFile.exists()) {
      throw Exception('Source wallpaper file does not exist');
    }

    final Uint8List bytes = await sourceFile.readAsBytes();
    if (bytes.isEmpty) {
      throw Exception('Source wallpaper file is empty');
    }

    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? decoded;
    ui.Image? rendered;

    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);

      final srcWidth = descriptor.width;
      final maxRenderWidth = config.blurStrength >= 50.0 ? 900 : 1080;
      final targetWidth =
          srcWidth > 0 ? math.min(srcWidth, maxRenderWidth) : maxRenderWidth;

      codec = await descriptor.instantiateCodec(targetWidth: targetWidth);
      final frame = await codec.getNextFrame();
      decoded = frame.image;

      final w = decoded.width;
      final h = decoded.height;
      final bounds = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder, bounds);

      // Opaque base ensures zero transparent edge bleed regardless of blur radius.
      canvas.drawColor(const Color(0xFF000000), ui.BlendMode.src);

      final double sigma = config.sigmaForWidth(w.toDouble());
      final Paint imagePaint = Paint()
        ..filterQuality = ui.FilterQuality.high
        ..colorFilter = config.colorFilterForTone()
        ..imageFilter = sigma > 0
            ? ui.ImageFilter.blur(
                sigmaX: sigma,
                sigmaY: sigma,
                tileMode: ui.TileMode.clamp,
              )
            : null;

      canvas.drawImage(decoded, Offset.zero, imagePaint);

      if (config.tone == AppleHomeTone.tinted && dominantColor != null) {
        canvas.drawRect(
          bounds,
          Paint()
            ..color = dominantColor.withValues(alpha: 0.24)
            ..blendMode = ui.BlendMode.srcATop,
        );
      }

      if (config.homeDim > 0) {
        canvas.drawRect(
          bounds,
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, config.homeDim.clamp(0.0, 0.55)),
        );
      }

      final picture = recorder.endRecording();
      rendered = await picture.toImage(w, h);
      picture.dispose();

      final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Failed to encode blurred home wallpaper');
      }

      final dir = outputDirectory ?? await getTemporaryDirectory();
      await _cleanupOldTempFiles(dir);

      final outFile = File(
        '${dir.path}${Platform.pathSeparator}$_tempFilePrefix${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      return outFile;
    } finally {
      rendered?.dispose();
      decoded?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  static Future<void> _cleanupOldTempFiles(Directory dir) async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(minutes: 5));
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.contains(_tempFilePrefix)) {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
          }
        }
      }
    } catch (_) {
      // Best-effort temp cleanup
    }
  }
}
