import 'package:flutter/material.dart';

/// Palette centralisée Touchly — à réutiliser partout au lieu de
/// redéfinir des constantes privées `_yellow`, `_navy`, etc. dans
/// chaque fichier.
class TouchlyColors {
  TouchlyColors._();

  static const bgTop       = Color(0xFF1A5AE8);
  static const bgDark      = Color(0xFF0A2A6E);
  static const bgLight     = Color(0xFF2979FF);
  static const bgDeep      = Color(0xFF060E30);
  static const surface     = Color(0xFF0D3A8E);
  static const sheet       = Color(0xFF0D1F52);
  static const yellow      = Color(0xFFFFD700);
  static const yellowDeep  = Color(0xFFFFB300);
  static const navy        = Color(0xFF0A1A4E);
  static const white       = Color(0xFFFFFFFF);
  static const textSub     = Color(0xFFB3C8F0);
  static const correct     = Color(0xFF22C55E);
  static const success     = Color(0xFF3DD68C);
  static const warn        = Color(0xFFFF6B35);
  static const danger      = Color(0xFFEF4444);
  static const error       = Color(0xFFFF5A7D);
  static const answerA     = Color(0xFF6366F1);
  static const answerB     = Color(0xFF8B5CF6);
  static const answerC     = Color(0xFFEC4899);
  static const violet      = Color(0xFF7C3AED);
  static const cyan        = Color(0xFF06B6D4);
  static const orange      = Color(0xFFF97316);
  static const emerald     = Color(0xFF10B981);
  static const amber       = Color(0xFFF59E0B);

  /// Couleurs des mains élastiques Touchly (jaune, rouge, vert, bleu).
  static const List<Color> handColors = [
    Color(0xFFFFD21F), Color(0xFFEA4C3A), Color(0xFF5FAE32), Color(0xFF3F78C0),
  ];

  static const List<Color> avatarPalette = [
    answerA, answerB, answerC, correct, warn, cyan, orange, yellow,
  ];

  /// Accent stable pour un thème (dérivé de son nom).
  static Color accentFor(String name) {
    const palette = [answerA, emerald, answerC, orange, cyan, violet];
    return palette[name.hashCode.abs() % palette.length];
  }

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [bgTop, bgDark, bgDeep],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient primaryButtonGradient = LinearGradient(
    colors: [yellow, yellowDeep],
  );
}
