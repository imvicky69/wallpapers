import 'dart:convert';
import 'package:flutter/material.dart';

enum ClockLayoutStyle {
  classic('classic', 'iOS Clean', 'Classic Apple horizontal clock'),
  stacked('stacked', 'StandBy Stack', 'Bold stacked hours & minutes'),
  editorial('editorial', 'Serif Lock', 'Refined iOS editorial serif');

  final String id;
  final String label;
  final String description;

  const ClockLayoutStyle(this.id, this.label, this.description);

  static ClockLayoutStyle fromId(String? id) {
    return ClockLayoutStyle.values
            .where((e) => e.id == id)
            .firstOrNull ??
        ClockLayoutStyle.classic;
  }
}

enum ClockThemePreset {
  iosDark(
    id: 'ios_dark',
    label: 'Midnight Glass',
    surfaceColor: Color(0xFF1C1C1E),
    borderColor: Color(0x33FFFFFF),
    primaryColor: Color(0xFFFFFFFF),
    secondaryColor: Color(0xFFA1A1A6),
    defaultAccentColor: Color(0xFFFF9F0A),
  ),
  iosLight(
    id: 'ios_light',
    label: 'Frost Light',
    surfaceColor: Color(0xFFFDFDFD),
    borderColor: Color(0x22000000),
    primaryColor: Color(0xFF111111),
    secondaryColor: Color(0xFF6B6B70),
    defaultAccentColor: Color(0xFF007AFF),
  ),
  standbyCoral(
    id: 'standby_coral',
    label: 'StandBy Red',
    surfaceColor: Color(0xFF000000),
    borderColor: Color(0x44FF453A),
    primaryColor: Color(0xFFFF453A),
    secondaryColor: Color(0xCCFF453A),
    defaultAccentColor: Color(0xFFFF453A),
  ),
  xweetPaper(
    id: 'xweet_paper',
    label: 'Xweet Paper',
    surfaceColor: Color(0xFFF0EFE6),
    borderColor: Color(0xFF171815),
    primaryColor: Color(0xFF171815),
    secondaryColor: Color(0xFF858779),
    defaultAccentColor: Color(0xFF171815),
  ),
  xweetCarbon(
    id: 'xweet_carbon',
    label: 'Xweet Neon',
    surfaceColor: Color(0xFF171815),
    borderColor: Color(0x55D7F36A),
    primaryColor: Color(0xFFD7F36A),
    secondaryColor: Color(0xFFB7A7D9),
    defaultAccentColor: Color(0xFFD7F36A),
  ),
  wallpaperGlass(
    id: 'wallpaper_glass',
    label: 'Wallpaper Glass',
    surfaceColor: Color(0xFF1A1B1E),
    borderColor: Color(0x40FFFFFF),
    primaryColor: Color(0xFFFFFFFF),
    secondaryColor: Color(0xFFE5E5EA),
    defaultAccentColor: Color(0xFFD7F36A),
    isWallpaperBackdrop: true,
  );

  final String id;
  final String label;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color secondaryColor;
  final Color defaultAccentColor;
  final bool isWallpaperBackdrop;

  const ClockThemePreset({
    required this.id,
    required this.label,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.secondaryColor,
    required this.defaultAccentColor,
    this.isWallpaperBackdrop = false,
  });

  static ClockThemePreset fromId(String? id) {
    return ClockThemePreset.values
            .where((e) => e.id == id)
            .firstOrNull ??
        ClockThemePreset.iosDark;
  }
}

class ClockAccentOption {
  final String label;
  final String? hex;
  final Color? color;

  const ClockAccentOption({
    required this.label,
    this.hex,
    this.color,
  });

  static const List<ClockAccentOption> presets = [
    ClockAccentOption(label: 'Auto'),
    ClockAccentOption(label: 'Lime', hex: '#D7F36A', color: Color(0xFFD7F36A)),
    ClockAccentOption(label: 'iOS Blue', hex: '#007AFF', color: Color(0xFF007AFF)),
    ClockAccentOption(label: 'Amber', hex: '#FF9F0A', color: Color(0xFFFF9F0A)),
    ClockAccentOption(label: 'Coral', hex: '#FF453A', color: Color(0xFFFF453A)),
    ClockAccentOption(label: 'Mint', hex: '#30D158', color: Color(0xFF30D158)),
    ClockAccentOption(label: 'Mist', hex: '#B7A7D9', color: Color(0xFFB7A7D9)),
  ];
}

class ClockWidgetConfig {
  final ClockLayoutStyle layout;
  final ClockThemePreset theme;
  final String? accentHex;
  final bool use24Hour;
  final bool showDate;
  final String pillLabel;
  final String? backdropWallpaperId;

  const ClockWidgetConfig({
    this.layout = ClockLayoutStyle.classic,
    this.theme = ClockThemePreset.iosDark,
    this.accentHex,
    this.use24Hour = false,
    this.showDate = true,
    this.pillLabel = 'XWEET',
    this.backdropWallpaperId,
  });

  Color get effectiveAccentColor {
    if (accentHex == null || accentHex!.trim().isEmpty) {
      return theme.defaultAccentColor;
    }
    try {
      final clean = accentHex!.replaceAll('#', '').trim();
      if (clean.length == 6) {
        return Color(int.parse('0xFF$clean'));
      } else if (clean.length == 8) {
        return Color(int.parse('0x$clean'));
      }
    } catch (_) {}
    return theme.defaultAccentColor;
  }

  ClockWidgetConfig copyWith({
    ClockLayoutStyle? layout,
    ClockThemePreset? theme,
    String? accentHex,
    bool clearAccentHex = false,
    bool? use24Hour,
    bool? showDate,
    String? pillLabel,
    String? backdropWallpaperId,
  }) {
    return ClockWidgetConfig(
      layout: layout ?? this.layout,
      theme: theme ?? this.theme,
      accentHex: clearAccentHex ? null : (accentHex ?? this.accentHex),
      use24Hour: use24Hour ?? this.use24Hour,
      showDate: showDate ?? this.showDate,
      pillLabel: pillLabel ?? this.pillLabel,
      backdropWallpaperId: backdropWallpaperId ?? this.backdropWallpaperId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'layout': layout.id,
      'theme': theme.id,
      'accentHex': accentHex,
      'use24Hour': use24Hour,
      'showDate': showDate,
      'pillLabel': pillLabel,
      'backdropWallpaperId': backdropWallpaperId,
    };
  }

  String encode() => jsonEncode(toJson());

  factory ClockWidgetConfig.fromJson(Map<String, dynamic> json) {
    return ClockWidgetConfig(
      layout: ClockLayoutStyle.fromId(json['layout'] as String?),
      theme: ClockThemePreset.fromId(json['theme'] as String?),
      accentHex: json['accentHex'] as String?,
      use24Hour: json['use24Hour'] as bool? ?? false,
      showDate: json['showDate'] as bool? ?? true,
      pillLabel: json['pillLabel'] as String? ?? 'XWEET',
      backdropWallpaperId: json['backdropWallpaperId'] as String?,
    );
  }

  factory ClockWidgetConfig.decode(String? raw) {
    if (raw == null || raw.isEmpty) return const ClockWidgetConfig();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return ClockWidgetConfig.fromJson(map);
    } catch (_) {
      return const ClockWidgetConfig();
    }
  }
}

enum FlipClockTheme {
  carbonMatte(
    id: 'carbon_matte',
    label: 'Carbon Matte',
    containerColor: Color(0xFF111210),
    tileColor: Color(0xFF1E201D),
    borderColor: Color(0x22FFFFFF),
    hourColor: Color(0xFFF0EFE6),
    minuteColor: Color(0xFFF0EFE6),
    secondaryColor: Color(0xFF8E9088),
    hingeColor: Color(0xCC090A08),
  ),
  paperMinimal(
    id: 'paper_minimal',
    label: 'Paper Minimal',
    containerColor: Color(0xFFF0EFE6),
    tileColor: Color(0xFFFFFFFF),
    borderColor: Color(0x26171815),
    hourColor: Color(0xFF171815),
    minuteColor: Color(0xFF171815),
    secondaryColor: Color(0xFF858779),
    hingeColor: Color(0x30171815),
  ),
  obsidianLime(
    id: 'obsidian_lime',
    label: 'Obsidian Lime',
    containerColor: Color(0xFF111210),
    tileColor: Color(0xFF161714),
    borderColor: Color(0x2CD7F36A),
    hourColor: Color(0xFFF0EFE6),
    minuteColor: Color(0xFFD7F36A),
    secondaryColor: Color(0xFFA1A396),
    hingeColor: Color(0xDD090A08),
  ),
  standbyRed(
    id: 'standby_red',
    label: 'StandBy Red',
    containerColor: Color(0xFF000000),
    tileColor: Color(0xFF1A1B19),
    borderColor: Color(0x24FF453A),
    hourColor: Color(0xFFFF453A),
    minuteColor: Color(0xFFFF453A),
    secondaryColor: Color(0xBBFF453A),
    hingeColor: Color(0xDD000000),
  );

  final String id;
  final String label;
  final Color containerColor;
  final Color tileColor;
  final Color borderColor;
  final Color hourColor;
  final Color minuteColor;
  final Color secondaryColor;
  final Color hingeColor;

  const FlipClockTheme({
    required this.id,
    required this.label,
    required this.containerColor,
    required this.tileColor,
    required this.borderColor,
    required this.hourColor,
    required this.minuteColor,
    required this.secondaryColor,
    required this.hingeColor,
  });

  static FlipClockTheme fromId(String? id) {
    return FlipClockTheme.values.where((e) => e.id == id).firstOrNull ??
        FlipClockTheme.carbonMatte;
  }
}

class FlipClockConfig {
  final FlipClockTheme theme;
  final bool use24Hour;
  final bool showDate;

  const FlipClockConfig({
    this.theme = FlipClockTheme.carbonMatte,
    this.use24Hour = false,
    this.showDate = false,
  });

  FlipClockConfig copyWith({
    FlipClockTheme? theme,
    bool? use24Hour,
    bool? showDate,
  }) {
    return FlipClockConfig(
      theme: theme ?? this.theme,
      use24Hour: use24Hour ?? this.use24Hour,
      showDate: showDate ?? this.showDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'theme': theme.id,
      'use24Hour': use24Hour,
      'showDate': showDate,
    };
  }

  String encode() => jsonEncode(toJson());

  factory FlipClockConfig.fromJson(Map<String, dynamic> json) {
    return FlipClockConfig(
      theme: FlipClockTheme.fromId(json['theme'] as String?),
      use24Hour: json['use24Hour'] as bool? ?? false,
      showDate: json['showDate'] as bool? ?? false,
    );
  }

  factory FlipClockConfig.decode(String? raw) {
    if (raw == null || raw.isEmpty) return const FlipClockConfig();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return FlipClockConfig.fromJson(map);
    } catch (_) {
      return const FlipClockConfig();
    }
  }
}
