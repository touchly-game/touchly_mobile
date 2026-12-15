import 'package:flutter/material.dart';

/// Palette centralisée Touchly — à réutiliser partout au lieu de
/// redéfinir des constantes privées `_yellow`, `_navy`, etc. dans
/// chaque fichier.
class TouchlyColors {
  TouchlyColors._();

  // ═══ Charte Touchly : logo + cartes du jeu physique + site touchly.shop ═══
  // Couleurs des cartes : rouge #E63A36, bleu #379AD4, vert #559F33, jaune
  // et violet (carte Chance « Vol de point »). Aucune autre teinte (orange,
  // rose, turquoise, bleu ciel) n'est utilisée : les anciens noms pointent
  // vers ces couleurs-là.

  // ── Fonds ──
  static const bgTop       = Color(0xFF1A5AE8);
  static const bgDark      = Color(0xFF0A2A6E);
  static const bgLight     = Color(0xFF2979FF);
  static const bgDeep      = Color(0xFF050614); // = fond du site
  static const surface     = Color(0xFF1E2862); // feuilles, fenêtres, cartes
  static const sheet       = Color(0xFF161D4A);

  // ── Logo ──
  static const brandYellow     = Color(0xFFFBD31F); // « Touch »
  static const brandYellowDeep = Color(0xFFE2B60E);
  static const brandRed        = Color(0xFFE63A36); // rouge Touchly (cartes et logo)
  static const brandRedDeep    = Color(0xFFB11918);
  static const brandBlue       = Color(0xFF2979FF); // bleu de l'appli
  static const brandBlueDeep   = Color(0xFF1A4FD0);
  static const brandNavy       = Color(0xFF242846); // contour du logo
  static const ink             = Color(0xFF0B1030); // contours « autocollant »
  static const night           = Color(0xFF050614); // fond du site

  // ── Cartes du jeu physique ──
  static const cardRed       = Color(0xFFE63A36); // carte réponse A
  static const cardBlue      = Color(0xFF379AD4); // carte réponse B
  static const cardGreen     = Color(0xFF559F33); // carte réponse C
  static const cardGreenDeep = Color(0xFF407732);
  static const cardViolet     = Color(0xFF7B38C7); // carte Chance « Vol de point »
  static const cardVioletDeep = Color(0xFF5C2D9D);
  static const questionBlue  = Color(0xFF379AD4); // carte question bleue
  static const questionRed   = Color(0xFFE63A36); // carte question rouge
  static const burstYellow   = Color(0xFFFDBB28); // explosion derrière A/B/C

  // ── Usages (anciens noms conservés pour toute l'appli) ──
  static const yellow      = brandYellow;
  static const yellowDeep  = brandYellowDeep;
  static const navy        = Color(0xFF0A1A4E);
  static const white       = Color(0xFFFFFFFF);
  static const textSub     = Color(0xFFB3C8F0);
  static const correct     = cardGreen;
  static const success     = cardGreen;
  static const warn        = cardRed;
  static const danger      = brandRed;
  static const error       = Color(0xFFFF7A66);
  static const answerA     = cardRed;
  static const answerB     = cardBlue;
  static const answerC     = cardGreen;
  static const violet      = cardViolet;
  static const cyan        = questionBlue;
  static const orange      = brandRed;
  static const emerald     = cardGreen;
  static const amber       = brandYellowDeep;

  /// Couleurs des mains élastiques Touchly (jaune, rouge, vert, bleu).
  static const List<Color> handColors = [
    Color(0xFFFFD21F), Color(0xFFEA4C3A), Color(0xFF5FAE32), Color(0xFF3F78C0),
  ];

  static const List<Color> avatarPalette = [
    cardRed, cardBlue, cardGreen, brandYellow,
    brandRedDeep, brandBlueDeep, cardGreenDeep, cardViolet,
  ];

  /// Accent stable pour un thème (dérivé de son nom).
  static Color accentFor(String name) {
    const palette = [cardRed, cardBlue, cardGreen, brandYellow];
    return palette[name.hashCode.abs() % palette.length];
  }

  /// Ramène une couleur quelconque (ex. accent saisi en base) sur la charte :
  /// rouge, jaune, vert, bleu ou violet Touchly selon sa teinte. Les gris
  /// restent sur le bleu nuit.
  static Color toBrand(int argb) {
    final r = ((argb >> 16) & 0xFF) / 255.0;
    final g = ((argb >> 8) & 0xFF) / 255.0;
    final b = (argb & 0xFF) / 255.0;
    final mx = [r, g, b].reduce((a, v) => a > v ? a : v);
    final mn = [r, g, b].reduce((a, v) => a < v ? a : v);
    final d = mx - mn;
    if (d < 0.12) return brandNavy; // gris / noir / blanc
    double h;
    if (mx == r) {
      h = 60 * (((g - b) / d) % 6);
    } else if (mx == g) {
      h = 60 * (((b - r) / d) + 2);
    } else {
      h = 60 * (((r - g) / d) + 4);
    }
    if (h < 0) h += 360;
    if (h < 35 || h >= 330) return cardRed; // rouges, oranges vifs, roses
    if (h < 70) return brandYellow; // oranges clairs, jaunes
    if (h < 165) return cardGreen; // verts
    if (h < 250) return cardBlue; // cyans, bleus
    if (h < 300) return cardViolet; // violets (carte « Vol de point »)
    return cardRed; // magentas
  }

  /// Texte lisible posé sur une couleur de la charte.
  static Color onColor(Color c) =>
      c.computeLuminance() > 0.45 ? ink : white;

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bgTop, bgDark, bgDeep],
    stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient primaryButtonGradient = LinearGradient(
    colors: [yellow, yellowDeep],
  );
}
