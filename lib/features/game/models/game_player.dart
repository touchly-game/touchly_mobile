/// Représente un joueur pendant une partie physique de Touchly.
///
/// Règles associées (voir `GameTable`) :
/// - `points`  : 0 → 5. À 5, le joueur remporte la partie.
/// - `bombs`   : 0 → 3. Avec 1 ou 2 bombes, le joueur continue à jouer
///   normalement ; à 3, il est éliminé (`isEliminated`).
/// - `chances` : cartes Chance gardées devant soi. Une carte attrapée à
///   une manche ne peut servir que contre une bombe attrapée plus tard.
///
/// La place autour de la table est l'ordre de la liste des joueurs
/// (ordre de saisie, dans le sens des aiguilles d'une montre).
class GamePlayer {
  final String id;
  final String name;
  final int points;
  final int bombs;
  final int chances;

  const GamePlayer({
    required this.id,
    required this.name,
    this.points = 0,
    this.bombs = 0,
    this.chances = 0,
  });

  bool get isEliminated => bombs >= 3;
  bool get isWinner => points >= 5;

  GamePlayer copyWith({
    String? name,
    int? points,
    int? bombs,
    int? chances,
  }) {
    return GamePlayer(
      id: id,
      name: name ?? this.name,
      points: points ?? this.points,
      bombs: bombs ?? this.bombs,
      chances: chances ?? this.chances,
    );
  }
}
