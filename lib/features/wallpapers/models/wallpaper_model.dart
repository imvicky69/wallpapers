import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class WallpaperModel {
  final String id;
  final String slug;
  final String title;
  final String description;
  final String category;
  final String collection;
  final String aspectRatio;
  final String dominantColor;
  final String paletteHex;
  final List<String> palette;
  final List<String> tags;
  final String phoneUrl;
  final String phoneThumbnailUrl;
  final String? desktopUrl;
  final String? desktopThumbnailUrl;
  final String authorName;
  final String authorUsername;
  final bool isFeatured;
  final bool isNew;
  final bool hasPhoneCrop;
  final bool hasDedicatedPhone;
  final Map<String, dynamic>? phoneCropCoords;
  final int? createdAt;
  final String? publishedAt;

  const WallpaperModel({
    required this.id,
    required this.slug,
    required this.title,
    required this.description,
    required this.category,
    required this.collection,
    this.aspectRatio = '16:9',
    required this.dominantColor,
    required this.paletteHex,
    required this.palette,
    required this.tags,
    required this.phoneUrl,
    required this.phoneThumbnailUrl,
    this.desktopUrl,
    this.desktopThumbnailUrl,
    required this.authorName,
    required this.authorUsername,
    this.isFeatured = false,
    this.isNew = false,
    this.hasPhoneCrop = false,
    this.hasDedicatedPhone = false,
    this.phoneCropCoords,
    this.createdAt,
    this.publishedAt,
  });

  /// Factory constructor to parse directly from Firestore DocumentSnapshot
  factory WallpaperModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return WallpaperModel.fromMap(data, doc.id);
  }

  /// Factory constructor to parse raw Map data
  factory WallpaperModel.fromMap(Map<String, dynamic> data, String id) {
    final urls = data['urls'] as Map<String, dynamic>? ?? {};
    final styling = data['styling'] as Map<String, dynamic>? ?? {};
    final classification = data['classification'] as Map<String, dynamic>? ?? {};
    final flags = data['flags'] as Map<String, dynamic>? ?? {};
    final storage = data['storage'] as Map<String, dynamic>? ?? {};
    final author = data['author'] as Map<String, dynamic>? ?? {};
    final metadata = data['metadata'] as Map<String, dynamic>? ?? {};

    final phone = urls['phone'] as String? ?? '';
    final phoneThumb = urls['phoneThumbnail'] as String? ?? phone;

    return WallpaperModel(
      id: id,
      slug: data['slug'] as String? ?? id,
      title: data['title'] as String? ?? 'Untitled Wallpaper',
      description: data['description'] as String? ?? '',
      category: classification['category'] as String? ?? 'Curated',
      collection: classification['collection'] as String? ?? '',
      aspectRatio: classification['aspectRatio'] as String? ?? '16:9',
      dominantColor: styling['dominantColor'] as String? ?? '#171815',
      paletteHex: styling['paletteHex'] as String? ?? '#D7F36A',
      palette: (styling['palette'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      tags: (styling['tags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      phoneUrl: phone,
      phoneThumbnailUrl: phoneThumb,
      desktopUrl: urls['desktop'] as String?,
      desktopThumbnailUrl: urls['desktopThumbnail'] as String?,
      authorName: author['displayName'] as String? ?? author['name'] as String? ?? 'Xweet',
      authorUsername: author['username'] as String? ?? 'xweet',
      isFeatured: flags['isFeatured'] as bool? ?? false,
      isNew: flags['isNew'] as bool? ?? false,
      hasPhoneCrop: flags['hasPhoneCrop'] as bool? ?? false,
      hasDedicatedPhone: flags['hasDedicatedPhone'] as bool? ?? false,
      phoneCropCoords: storage['phoneCropCoords'] as Map<String, dynamic>?,
      createdAt: metadata['createdAt'] is int
          ? metadata['createdAt'] as int
          : (metadata['createdAt'] is num
              ? (metadata['createdAt'] as num).toInt()
              : null),
      publishedAt: metadata['publishedAt'] as String?,
    );
  }

  /// Serializes model to a flat JSON map for local widget snapshot persistence
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'slug': slug,
      'title': title,
      'description': description,
      'category': category,
      'collection': collection,
      'aspectRatio': aspectRatio,
      'dominantColor': dominantColor,
      'paletteHex': paletteHex,
      'palette': palette,
      'tags': tags,
      'phoneUrl': phoneUrl,
      'phoneThumbnailUrl': phoneThumbnailUrl,
      'desktopUrl': desktopUrl,
      'desktopThumbnailUrl': desktopThumbnailUrl,
      'authorName': authorName,
      'authorUsername': authorUsername,
      'isFeatured': isFeatured,
      'isNew': isNew,
      'hasPhoneCrop': hasPhoneCrop,
      'hasDedicatedPhone': hasDedicatedPhone,
      'phoneCropCoords': phoneCropCoords,
      'createdAt': createdAt,
      'publishedAt': publishedAt,
    };
  }

  /// Restores model from a flat JSON map created by [toJson]
  factory WallpaperModel.fromJson(Map<String, dynamic> json) {
    return WallpaperModel(
      id: json['id'] as String? ?? '',
      slug: json['slug'] as String? ?? (json['id'] as String? ?? ''),
      title: json['title'] as String? ?? 'Untitled Wallpaper',
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? 'Curated',
      collection: json['collection'] as String? ?? '',
      aspectRatio: json['aspectRatio'] as String? ?? '16:9',
      dominantColor: json['dominantColor'] as String? ?? '#171815',
      paletteHex: json['paletteHex'] as String? ?? '#D7F36A',
      palette: (json['palette'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      tags: (json['tags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      phoneUrl: json['phoneUrl'] as String? ?? '',
      phoneThumbnailUrl: json['phoneThumbnailUrl'] as String? ?? '',
      desktopUrl: json['desktopUrl'] as String?,
      desktopThumbnailUrl: json['desktopThumbnailUrl'] as String?,
      authorName: json['authorName'] as String? ?? 'Xweet',
      authorUsername: json['authorUsername'] as String? ?? 'xweet',
      isFeatured: json['isFeatured'] as bool? ?? false,
      isNew: json['isNew'] as bool? ?? false,
      hasPhoneCrop: json['hasPhoneCrop'] as bool? ?? false,
      hasDedicatedPhone: json['hasDedicatedPhone'] as bool? ?? false,
      phoneCropCoords: json['phoneCropCoords'] as Map<String, dynamic>?,
      createdAt: json['createdAt'] is num
          ? (json['createdAt'] as num).toInt()
          : null,
      publishedAt: json['publishedAt'] as String?,
    );
  }

  /// Safe parsed Dominant Color for zero-latency UI placeholders
  Color get dominantColorParsed {
    return parseHexColor(dominantColor, fallback: const Color(0xFF171815));
  }

  /// Safe parsed Palette Accent Color
  Color get paletteColorParsed {
    return parseHexColor(paletteHex, fallback: const Color(0xFFD7F36A));
  }

  /// Clean display category name for cards and badges
  String get categoryDisplayName {
    const map = {
      'flower': 'Flower',
      'flowers': 'Flower',
      'amoled mobile': 'AMOLED',
      'nature vertical': 'Nature',
      'anime vertical': 'Anime',
      'aesthetic portrait': 'Portrait',
    };
    final clean = category.trim().toLowerCase();
    if (map.containsKey(clean)) return map[clean]!;
    if (category.isEmpty) return 'Curated';
    return category[0].toUpperCase() + category.substring(1);
  }

  /// Converts a hex color string (e.g. #111B2A or 111B2A) to Color
  static Color parseHexColor(String hex, {required Color fallback}) {
    try {
      final clean = hex.replaceAll('#', '').trim();
      if (clean.length == 6) {
        return Color(int.parse('0xFF$clean'));
      } else if (clean.length == 8) {
        return Color(int.parse('0x$clean'));
      }
      return fallback;
    } catch (_) {
      return fallback;
    }
  }

  /// Check if the model has a valid phone asset
  bool get hasValidPhoneAsset => phoneThumbnailUrl.isNotEmpty;

  /// Whether this wallpaper is native portrait/mobile-only (i.e. has no 16:9 desktop master)
  bool get isNativeMobileOnly {
    // 1. Aspect ratio is explicitly vertical
    final ar = aspectRatio.trim().toLowerCase();
    if (ar == '9:16' || ar == '9:19.5' || ar == '9:20' || ar == 'portrait' || ar == 'vertical') {
      return true;
    }
    // 2. Collection indicates mobile/lockscreen edition
    final col = collection.trim().toLowerCase();
    if (col.contains('mobile') || col.contains('lockscreen')) {
      return true;
    }
    // 3. Category indicates vertical/mobile
    final cat = category.trim().toLowerCase();
    if (cat.contains('vertical') || cat.contains('mobile portrait') || cat.contains('aesthetic portrait')) {
      return true;
    }
    // 4. Desktop URL is missing or identical to phone URL, or points to the /phone/ folder
    if (desktopUrl == null || desktopUrl!.isEmpty) {
      return true;
    }
    if (desktopUrl == phoneUrl) {
      return true;
    }
    if (desktopUrl!.contains('/phone/')) {
      return true;
    }
    return false;
  }

  /// Check if this wallpaper has an associated 16:9 4K desktop master available for custom framing
  bool get canAdjustCrop {
    if (isNativeMobileOnly) return false;
    if (desktopUrl == null || desktopUrl!.isEmpty) return false;
    if (desktopUrl == phoneUrl) return false;
    if (desktopUrl!.contains('/phone/')) return false;
    return true;
  }

  /// Resolves the full 4K Desktop Master URL for custom cropping
  String get fullDesktopUrl {
    if (desktopUrl != null &&
        desktopUrl!.isNotEmpty &&
        !desktopUrl!.contains('/phone/')) {
      return desktopUrl!;
    }
    return 'https://cdn.xweet.in/wallpapers/$slug.webp';
  }
}
