import 'dart:ui';

import 'package:touchly/features/economy/economy_rules.dart';

/// Thème de questions (table `themes`).
class AppTheme {
  final String id;
  final String name;
  final String? description;
  final String? imageUrl;
  final String emoji;
  final Color? accentColor;

  /// Coût de déblocage en points Touchly.
  final int pointPrice;

  /// 1, 2, 3 = thèmes offerts au départ (voir SQL `grant_starter_pack`).
  final int? starterRank;

  const AppTheme({
    required this.id,
    required this.name,
    this.description,
    this.imageUrl,
    this.emoji = '🎮',
    this.accentColor,
    this.pointPrice = EconomyRules.themeUnlockCost,
    this.starterRank,
  });

  factory AppTheme.fromMap(Map<String, dynamic> m) => AppTheme(
        id: m['id'] as String,
        name: m['name'] as String,
        description: m['description'] as String?,
        imageUrl: m['image_url'] as String?,
        emoji: m['emoji'] as String? ?? '🎮',
        accentColor: _parseColor(m['accent_color'] as String?),
        pointPrice: (m['point_price'] as num?)?.toInt() ?? EconomyRules.themeUnlockCost,
        starterRank: (m['starter_rank'] as num?)?.toInt(),
      );

  static Color? _parseColor(String? hex) {
    if (hex == null || hex.trim().isEmpty) return null;
    final value = int.tryParse(hex.trim().replaceFirst('#', ''), radix: 16);
    if (value == null) return null;
    return Color(hex.trim().length <= 7 ? 0xFF000000 | value : value);
  }
}
