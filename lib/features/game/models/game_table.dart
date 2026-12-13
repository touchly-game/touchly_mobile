import 'package:touchly/features/game/models/game_player.dart';

/// Côté de la table, vu par le joueur qui transmet la bombe.
enum TableSide { left, right }

/// Utilisation d'une carte Chance contre une bombe qu'on vient d'attraper.
enum ChanceUse {
  /// Désamorçage : la bombe est annulée.
  defuse,

  /// Détournement vers le voisin de gauche.
  passLeft,

  /// Détournement vers le voisin de droite.
  passRight,
}

extension ChanceUseSide on ChanceUse {
  TableSide? get side => switch (this) {
        ChanceUse.passLeft => TableSide.left,
        ChanceUse.passRight => TableSide.right,
        ChanceUse.defuse => null,
      };
}

/// Une bombe attrapée pendant la manche, et la carte Chance éventuellement
/// jouée pour s'en débarrasser.
class BombCatch {
  final String playerId;
  final ChanceUse? chance;
  const BombCatch(this.playerId, {this.chance});
}

/// Résultat d'une manche, saisi par le maître du jeu (popup de fin de manche).
///
/// La touche anticipée ("avant le GO") n'est pas un résultat de manche :
/// c'est un événement en cours de manche (`excludeForCurrentRound()`).
class RoundOutcome {
  final String? correctPlayerId;
  final List<BombCatch> bombs;
  final List<String> chanceCatcherIds;

  const RoundOutcome({
    this.correctPlayerId,
    this.bombs = const [],
    this.chanceCatcherIds = const [],
  });
}

/// Pourquoi une bombe ne peut pas être transmise d'un côté.
enum PassBlock {
  /// Plus aucun autre joueur en jeu.
  noNeighbor,
}

/// Destinataire possible d'une bombe transmise d'un côté de la table.
class PassOption {
  final TableSide side;
  final GamePlayer? target;
  final PassBlock? block;
  const PassOption({required this.side, this.target, this.block});

  bool get isAvailable => target != null && block == null;
}

/// Règles de la table (sans Flutter, testables).
///
/// Placement : l'ordre de la liste des joueurs est l'ordre autour de la
/// table, saisi dans le sens des aiguilles d'une montre. Pour un joueur
/// assis face au centre, le joueur suivant dans la liste est donc à sa
/// GAUCHE et le précédent à sa DROITE (la liste « boucle » : après le
/// dernier vient le premier). Les joueurs éliminés quittent la table :
/// les voisins sont recalculés automatiquement parmi les joueurs restants.
class GameTable {
  GameTable._();

  static const int bombsToEliminate = 3;
  static const int pointsToWin = 5;

  /// Voisin encore en jeu de [playerId] du côté [side]
  /// (null s'il ne reste personne d'autre).
  static GamePlayer? neighbor(List<GamePlayer> players, String playerId, TableSide side) {
    final n = players.length;
    final start = players.indexWhere((p) => p.id == playerId);
    if (start == -1 || n < 2) return null;
    final step = side == TableSide.left ? 1 : -1;
    for (var k = 1; k < n; k++) {
      final p = players[((start + step * k) % n + n) % n];
      if (!p.isEliminated) return p;
    }
    return null;
  }

  /// Destinataire d'une bombe transmise par [holderId] du côté [side] :
  /// toujours le voisin encore en jeu de ce côté, qu'il ait déjà une carte
  /// ce tour-ci ou non. Seuls les joueurs éliminés sont sautés.
  static PassOption passOption(List<GamePlayer> players, String holderId, TableSide side) {
    final target = neighbor(players, holderId, side);
    if (target == null) return PassOption(side: side, block: PassBlock.noNeighbor);
    return PassOption(side: side, target: target);
  }

  /// Applique une manche et renvoie la nouvelle liste de joueurs.
  ///
  /// Les règles sont vérifiées ici (et pas seulement à l'écran) :
  /// - un joueur éliminé ou exclu de la manche ne reçoit rien ;
  /// - une seule carte par joueur et par manche ;
  /// - une carte Chance ne peut être jouée que si le joueur en avait une
  ///   AVANT la manche (jamais à la première question) ;
  /// - une bombe transmise va au voisin réel (gauche ou droite) encore en
  ///   jeu, même s'il a déjà attrapé une carte ce tour-ci ;
  /// - élimination uniquement à la 3e bombe.
  static List<GamePlayer> applyRound(
    List<GamePlayer> players,
    RoundOutcome outcome, {
    Set<String> excludedIds = const {},
  }) {
    final byId = {for (final p in players) p.id: p};
    final next = [...players];
    int idx(String id) => next.indexWhere((p) => p.id == id);
    bool playable(String id) {
      final p = byId[id];
      return p != null && !p.isEliminated && !excludedIds.contains(id);
    }

    // Une seule carte par joueur : la première catégorie saisie l'emporte.
    final taken = <String>{};
    final correctId = outcome.correctPlayerId != null && playable(outcome.correctPlayerId!)
        ? outcome.correctPlayerId
        : null;
    if (correctId != null) taken.add(correctId);
    final bombs = <BombCatch>[
      for (final b in outcome.bombs)
        if (playable(b.playerId) && taken.add(b.playerId)) b,
    ];
    final chanceCatchers = [
      for (final id in outcome.chanceCatcherIds)
        if (playable(id) && taken.add(id)) id,
    ];

    // 1. Bonne réponse : +1 point.
    if (correctId != null) {
      final i = idx(correctId);
      next[i] = next[i].copyWith(points: next[i].points + 1);
    }

    // 2. Cartes Chance attrapées : gardées pour une prochaine bombe.
    for (final id in chanceCatchers) {
      final i = idx(id);
      next[i] = next[i].copyWith(chances: next[i].chances + 1);
    }

    // 3. Bombes (voisins calculés sur la table en début de manche).
    final bombReceivers = <String>[];
    for (final b in bombs) {
      final holder = byId[b.playerId]!;
      final use = b.chance;
      if (use != null && holder.chances > 0) {
        final side = use.side;
        if (side == null) {
          _spendChance(next, idx(holder.id)); // désamorçage
          continue;
        }
        final option = passOption(players, holder.id, side);
        if (option.isAvailable) {
          _spendChance(next, idx(holder.id));
          bombReceivers.add(option.target!.id);
          continue;
        }
      }
      bombReceivers.add(holder.id); // pas de carte Chance valable : il garde la bombe
    }
    for (final id in bombReceivers) {
      final i = idx(id);
      if (next[i].isEliminated) continue;
      next[i] = next[i].copyWith(bombs: next[i].bombs + 1);
    }

    return next;
  }

  static void _spendChance(List<GamePlayer> list, int i) =>
      list[i] = list[i].copyWith(chances: list[i].chances - 1);

  /// Gagnant après une manche : premier à 5 points, sinon dernier en jeu.
  static GamePlayer? winnerOf(List<GamePlayer> players) {
    for (final p in players) {
      if (p.isWinner && !p.isEliminated) return p;
    }
    final alive = players.where((p) => !p.isEliminated).toList();
    if (players.length > 1 && alive.length == 1) return alive.first;
    return null;
  }
}
