/// Règles du mode Championnat.
///
/// ⚠️ Doivent rester identiques à la migration SQL
/// `supabase/migrations/20261124_touchly_championship.sql` : c'est le
/// serveur qui fait foi au moment de valider une manche. Ces règles
/// servent à l'affichage (aperçus, prochain multiplicateur, paliers).
class ChampionshipRules {
  ChampionshipRules._();

  static const int minPlayers = 2;
  static const int maxPlayers = 8;
  static const int maxNameLength = 40;
  static const int maxPlayerNameLength = 30;

  // ── Barème d'une manche (score brut) ───────────────────────
  static const int pointsPerCorrectAnswer = 100;
  static const int pointsPerBomb = 50; // retirés, jamais sous 0
  static const int winnerBonus = 200;

  /// Score brut d'un joueur sur une partie.
  static int rawScore({required int correctAnswers, required int bombs, required bool isWinner}) {
    final base = correctAnswers * pointsPerCorrectAnswer - bombs * pointsPerBomb;
    return (base < 0 ? 0 : base) + (isWinner ? winnerBonus : 0);
  }

  // ── Multiplicateur ─────────────────────────────────────────
  // Stocké en dixièmes : 10 = x1.0, 11 = x1.1, 12 = x1.2…

  /// Multiplicateur (en dixièmes) de la manche [roundNumber] (1, 2, 3…).
  static int multiplierTenthsFor(int roundNumber) => 10 + (roundNumber < 1 ? 0 : roundNumber - 1);

  /// Multiplicateur de la prochaine manche, après [validatedRounds] manches validées.
  static int nextMultiplierTenths(int validatedRounds) => multiplierTenthsFor(validatedRounds + 1);

  /// Score pondéré (arrondi à l'entier le plus proche ; exact avec le barème).
  static int weightedScore(int rawScore, int multiplierTenths) => (rawScore * multiplierTenths + 5) ~/ 10;

  /// "x1.2"
  static String formatMultiplier(int tenths) => 'x${tenths ~/ 10}.${tenths % 10}';

  /// "1 380" (espace insécable comme séparateur de milliers).
  static String formatPoints(num value) {
    final digits = value.round().abs().toString();
    final buf = StringBuffer(value < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write('\u00A0');
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  // ── Paliers (badges de progression) ────────────────────────
  static const List<ChampionshipMilestone> milestones = [
    ChampionshipMilestone(rounds: 1, emoji: '🎬', title: 'Coup d\'envoi'),
    ChampionshipMilestone(rounds: 3, emoji: '🔥', title: 'Rivalité'),
    ChampionshipMilestone(rounds: 5, emoji: '⭐', title: 'Grand classique'),
    ChampionshipMilestone(rounds: 10, emoji: '👑', title: 'Légende'),
    ChampionshipMilestone(rounds: 20, emoji: '🏛️', title: 'Panthéon'),
  ];

  /// Dernier palier atteint (null avant la première manche).
  static ChampionshipMilestone? milestoneFor(int validatedRounds) {
    ChampionshipMilestone? current;
    for (final m in milestones) {
      if (validatedRounds >= m.rounds) current = m;
    }
    return current;
  }

  /// Prochain palier à atteindre (null si tous sont atteints).
  static ChampionshipMilestone? nextMilestone(int validatedRounds) {
    for (final m in milestones) {
      if (validatedRounds < m.rounds) return m;
    }
    return null;
  }

  /// Palier franchi exactement à cette manche (pour la célébration).
  static ChampionshipMilestone? milestoneReachedAt(int roundNumber) {
    for (final m in milestones) {
      if (m.rounds == roundNumber) return m;
    }
    return null;
  }
}

class ChampionshipMilestone {
  final int rounds;
  final String emoji;
  final String title;
  const ChampionshipMilestone({required this.rounds, required this.emoji, required this.title});
}
