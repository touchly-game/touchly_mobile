/// Règles de l'économie Touchly.
///
/// ⚠️ Le serveur (SQL `supabase/migrations/20261123_touchly_economy.sql`)
/// applique exactement les mêmes valeurs : c'est lui qui calcule les points
/// gagnés et valide chaque achat. Ces constantes servent à l'affichage.
/// Si tu changes une valeur ici, change-la aussi dans le SQL.
class EconomyRules {
  EconomyRules._();

  // ── Parties ───────────────────────────────────────────────
  /// Nombre de questions d'une partie complète.
  static const int questionsPerGame = 15;

  /// Points d'une partie menée jusqu'au bout (100 %).
  static const int pointsFullGame = 50;

  /// Points si la partie s'arrête avant le premier palier (victoire rapide).
  static const int pointsBelowFirstTier = 10;

  /// Paliers de progression de la partie → points gagnés.
  static const List<RewardTier> tiers = [
    RewardTier(percent: 50, points: 25),
    RewardTier(percent: 75, points: 35),
    RewardTier(percent: 100, points: pointsFullGame),
  ];

  // ── Thèmes & questions ────────────────────────────────────
  /// Coût de déblocage d'un thème.
  static const int themeUnlockCost = 100;

  /// Coût d'une extension de questions.
  static const int extensionCost = 50;

  /// Nombre de questions ajoutées par une extension.
  static const int extensionSize = 25;

  /// Nombre d'extensions pour compléter un thème (50 % + 25 + 25 = 100 %).
  static const int maxExtensionsPerTheme = 2;

  /// Part des questions disponible dès qu'un thème est débloqué.
  static const double baseShare = 0.5;

  /// Nombre de thèmes offerts à l'inscription.
  static const int starterThemeCount = 3;

  // ── Achat de points ───────────────────────────────────────
  /// Identifiant du produit dans App Store Connect / Google Play Console.
  static const String pointsPackProductId = 'touchly_points_1000';
  static const int pointsPackAmount = 1000;
  static const String pointsPackFallbackPrice = '1,99 €';

  // ── Calculs ───────────────────────────────────────────────

  /// Points gagnés pour [played] questions jouées sur [target].
  static int pointsFor(int played, int target) {
    if (target <= 0 || played <= 0) return 0;
    var points = pointsBelowFirstTier;
    for (final tier in tiers) {
      if (played * 100 >= target * tier.percent) points = tier.points;
    }
    return points;
  }

  /// Ajouter un joueur à un championnat déjà commencé (miroir de la
  /// constante SQL de `add_championship_player`). = 2 thèmes = 4 parties
  /// complètes ≈ 0,40 € avec le pack de points.
  static const int championshipPlayerCost = 200;

  /// Touchly Mix : points proportionnels aux questions réellement jouées
  /// (miroir de la fonction SQL `touchly_mix_points`).
  /// Ex. 5 jouées sur 10 → 50 × 5/10 = 25 pts.
  static int mixPointsFor(int played, int target) {
    if (target <= 0 || played <= 0) return 0;
    final p = played > target ? target : played;
    return (pointsFullGame * p / target).round();
  }

  /// Prochain palier à atteindre (null si 100 % atteint).
  static RewardTier? nextTier(int played, int target) {
    for (final tier in tiers) {
      if (played * 100 < target * tier.percent) return tier;
    }
    return null;
  }

  /// Nombre de questions nécessaires pour atteindre un palier.
  static int questionsForTier(RewardTier tier, int target) =>
      (target * tier.percent / 100).ceil();

  /// Questions disponibles selon le nombre d'extensions (miroir du SQL).
  static int availableQuestions(int total, int extensions) {
    if (total <= 0) return 0;
    if (extensions >= maxExtensionsPerTheme) return total;
    final base = (total * baseShare).ceil();
    final value = base + extensionSize * extensions;
    return value > total ? total : value;
  }
}

/// Un palier de récompense : atteindre [percent] % de la partie rapporte [points].
class RewardTier {
  final int percent;
  final int points;
  const RewardTier({required this.percent, required this.points});
}
