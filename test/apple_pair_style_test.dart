import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xweet_wallpapers/core/services/wallpaper_blur_service.dart';
import 'package:xweet_wallpapers/features/wallpapers/models/apple_pair_style_config.dart';

void main() {
  group('ApplePairStyleConfig', () {
    test('defaults to iOS Classic preset values', () {
      const config = ApplePairStyleConfig();
      expect(config.blurStrength, 42.0);
      expect(config.homeDim, 0.12);
      expect(config.tone, AppleHomeTone.natural);
      expect(config.matchingPreset, AppleBlurPreset.classic);
    });

    test('clamps out-of-range blur and dim values', () {
      final clamped = const ApplePairStyleConfig().copyWith(
        blurStrength: 150,
        homeDim: 0.9,
      );
      expect(clamped.blurStrength, 100.0);
      expect(clamped.homeDim, 0.50);
    });

    test('computes proportional sigma based on target width', () {
      const zeroBlur = ApplePairStyleConfig(blurStrength: 0.0);
      expect(zeroBlur.sigmaForWidth(1080), 0.0);

      const fullBlur = ApplePairStyleConfig(blurStrength: 100.0);
      expect(fullBlur.sigmaForWidth(1000), closeTo(55.0, 0.001));
      expect(fullBlur.sigmaForWidth(200), closeTo(11.0, 0.001));
    });

    test('serializes and restores cleanly from JSON', () {
      const original = ApplePairStyleConfig(
        blurStrength: 68.0,
        homeDim: 0.18,
        tone: AppleHomeTone.tinted,
      );
      final restored = ApplePairStyleConfig.fromJsonString(original.toJsonString());
      expect(restored.blurStrength, 68.0);
      expect(restored.homeDim, 0.18);
      expect(restored.tone, AppleHomeTone.tinted);
      expect(restored.matchingPreset, AppleBlurPreset.frosted);
    });
  });

  group('WallpaperBlurService', () {
    testWidgets('renders blurred and dimmed PNG output file', (tester) async {
      await tester.runAsync(() async {
        final tempDir = await Directory.systemTemp.createTemp('xweet_blur_test_');
        try {
          // Generate a simple 120x240 test PNG
          final recorder = ui.PictureRecorder();
          final canvas = ui.Canvas(recorder, const Rect.fromLTWH(0, 0, 120, 240));
          canvas.drawRect(
            const Rect.fromLTWH(0, 0, 120, 240),
            Paint()..color = const Color(0xFF3A7BD5),
          );
          canvas.drawCircle(
            const Offset(60, 120),
            32,
            Paint()..color = const Color(0xFFD7F36A),
          );
          final picture = recorder.endRecording();
          final img = await picture.toImage(120, 240);
          final pngBytes = await img.toByteData(format: ui.ImageByteFormat.png);
          img.dispose();
          picture.dispose();

          final sourceFile = File('${tempDir.path}/source.png');
          await sourceFile.writeAsBytes(pngBytes!.buffer.asUint8List());

          final outputFile = await WallpaperBlurService.renderHomeWallpaper(
            sourceFile: sourceFile,
            config: const ApplePairStyleConfig(
              blurStrength: 68.0,
              homeDim: 0.2,
              tone: AppleHomeTone.tinted,
            ),
            dominantColor: const Color(0xFFD7F36A),
            outputDirectory: tempDir,
          );

          expect(await outputFile.exists(), isTrue);
          final outBytes = await outputFile.readAsBytes();
          expect(outBytes.length, greaterThan(100));
        } finally {
          await tempDir.delete(recursive: true);
        }
      });
    });
  });
}
