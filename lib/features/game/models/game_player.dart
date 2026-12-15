/// Représente un joueur pendant une partie physique de Touchly.
///
/// Règles associées (voir `GameTable`) :
/// - `points`  : 0 → 5. À 5, le joueur remporte la partie.
/// - `bombs`   : 0 → 3. Avec 1 ou 2 bombes, le joueur continue à jouer
///   normalement ; à 3, il est éliminé (`isEliminated`).
/// - `chances` : carte Chance (protection contre une bombe) gardée devant
///   soi. Une carte attrapée à une manche ne peut servir que contre une
///   bombe attrapée plus tard.
/// - `steals`  : carte Chance « Vol de point » gardée devant soi : elle
///   permet de voler un point à un adversaire, tout de suite ou plus tard.
///
/// Une seule carte Chance à la fois (Chance ou Vol de point) : on ne
/// peut pas les accumuler ([hasChanceCard]).
///
/// La place autour de la table est l'ordre de la liste des joueurs
/// (sens des aiguilles d'une montre, confirmé sur le plan de table).
class GamePlayer {
  final String id;
  final String name;
  final int points;
  final int bombs;
  final int chances;
  final int steals;

  const GamePlayer({
    required this.id,
    required this.name,
    this.points = 0,
    this.bombs = 0,
    this.chances = 0,
    this.steals = 0,
  });

  /// Nombre maximum de cartes Chance (toutes sortes confondues) gardées
  /// devant soi : les règles interdisent de les accumuler.
  static const int maxChanceCards = 1;

  bool get isEliminated => bombs >= 3;
  bool get isWinner => points >= 5;

  /// Le joueur a déjà une carte Chance devant lui (Chance ou Vol de point) :
  /// il ne peut pas en prendre une autre.
  bool get hasChanceCard => chances + steals >= maxChanceCards;

  GamePlayer copyWith({
    String? name,
    int? points,
    int? bombs,
    int? chances,
    int? steals,
  }) {
    return GamePlayer(
      id: id,
      name: name ?? this.name,
      points: points ?? this.points,
      bombs: bombs ?? this.bombs,
      chances: chances ?? this.chances,
      steals: steals ?? this.steals,
    );
  }
}
