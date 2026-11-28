import 'dart:convert';
import 'dart:ui';

/// Curated one-tap blur & contrast presets for Apple-style paired wallpapers.
enum AppleBlurPreset {
  subtle(
    label: 'Subtle',
    blurStrength: 18.0,
    homeDim: 0.06,
  ),
  classic(
    label: 'iOS Classic',
    blurStrength: 42.0,
    homeDim: 0.12,
  ),
  frosted(
    label: 'Frosted',
    blurStrength: 68.0,
    homeDim: 0.18,
  ),
  dreamy(
    label: 'Dreamy',
    blurStrength: 92.0,
    homeDim: 0.24,
  );

  final String label;
  final double blurStrength;
  final double homeDim;

  const AppleBlurPreset({
    required this.label,
    required this.blurStrength,
    required this.homeDim,
  });
}

/// Optional color/tone treatment applied to the blurred Home Screen wallpaper.
enum AppleHomeTone {
  natural('Natural'),
  vivid('Vivid'),
  muted('Muted'),
  tinted('Tint');

  final String label;

  const AppleHomeTone(this.label);
}

/// Configuration for an Apple-style paired wallpaper:
/// crisp Lock Screen + customizable blurred/dimmed Home Screen.
class ApplePairStyleConfig {
  final double blurStrength; // 0..100
  final double homeDim; // 0.0..0.50
  final AppleHomeTone tone;

  const ApplePairStyleConfig({
    this.blurStrength = 42.0,
    this.homeDim = 0.12,
    this.tone = AppleHomeTone.natural,
  });

  factory ApplePairStyleConfig.fromPreset(
    AppleBlurPreset preset, {
    AppleHomeTone tone = AppleHomeTone.natural,
  }) {
    return ApplePairStyleConfig(
      blurStrength: preset.blurStrength,
      homeDim: preset.homeDim,
      tone: tone,
    );
  }

  ApplePairStyleConfig copyWith({
    double? blurStrength,
    double? homeDim,
    AppleHomeTone? tone,
  }) {
    return ApplePairStyleConfig(
      blurStrength: (blurStrength ?? this.blurStrength).clamp(0.0, 100.0),
      homeDim: (homeDim ?? this.homeDim).clamp(0.0, 0.50),
      tone: tone ?? this.tone,
    );
  }

  /// Computes a width-proportional Gaussian blur sigma so live Flutter preview
  /// and rendered Home Screen output match visually regardless of widget size.
  double sigmaForWidth(double width) {
    final clamped = blurStrength.clamp(0.0, 100.0);
    if (clamped <= 0.0 || width <= 0.0) return 0.0;
    return (clamped / 100.0) * 0.055 * width;
  }

  /// Returns the matching preset if current blur & dim closely match one.
  AppleBlurPreset? get matchingPreset {
    for (final preset in AppleBlurPreset.values) {
      final blurDiff = (blurStrength - preset.blurStrength).abs();
      final dimDiff = (homeDim - preset.homeDim).abs();
      if (blurDiff <= 1.0 && dimDiff <= 0.015) {
        return preset;
      }
    }
    return null;
  }

  /// Returns an optional saturation ColorFilter for [tone] (tint is applied as overlay).
  ColorFilter? colorFilterForTone() {
    switch (tone) {
      case AppleHomeTone.vivid:
        return ColorFilter.matrix(_saturationMatrix(1.28));
      case AppleHomeTone.muted:
        return ColorFilter.matrix(_saturationMatrix(0.55));
      case AppleHomeTone.natural:
      case AppleHomeTone.tinted:
        return null;
    }
  }

  static List<double> _saturationMatrix(double saturation) {
    const double lumR = 0.2126;
    const double lumG = 0.7152;
    const double lumB = 0.0722;
    final double inv = 1.0 - saturation;
    final double r = inv * lumR;
    final double g = inv * lumG;
    final double b = inv * lumB;

    return <double>[
      r + saturation, g, b, 0, 0,
      r, g + saturation, b, 0, 0,
      r, g, b + saturation, 0, 0,
      0, 0, 0, 1, 0,
    ];
  }

  Map<String, dynamic> toJson() {
    return {
      'blurStrength': blurStrength,
      'homeDim': homeDim,
      'tone': tone.name,
    };
  }

  String toJsonString() => jsonEncode(toJson());

  factory ApplePairStyleConfig.fromJson(Map<String, dynamic> json) {
    final blur = (json['blurStrength'] as num?)?.toDouble() ?? 42.0;
    final dim = (json['homeDim'] as num?)?.toDouble() ?? 0.12;
    final toneName = json['tone'] as String?;
    final tone = AppleHomeTone.values.firstWhere(
      (e) => e.name == toneName,
      orElse: () => AppleHomeTone.natural,
    );
    return ApplePairStyleConfig(
      blurStrength: blur.clamp(0.0, 100.0),
      homeDim: dim.clamp(0.0, 0.50),
      tone: tone,
    );
  }

  factory ApplePairStyleConfig.fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const ApplePairStyleConfig();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ApplePairStyleConfig.fromJson(decoded);
      }
    } catch (_) {
      // Fallback to default config if stored JSON is malformed
    }
    return const ApplePairStyleConfig();
  }
}
