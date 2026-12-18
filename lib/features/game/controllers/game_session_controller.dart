import 'package:flutter/foundation.dart';
import 'package:touchly/features/game/models/game_player.dart';
import 'package:touchly/features/game/models/game_table.dart';

export 'package:touchly/features/game/models/game_table.dart'
    show RoundOutcome, BombCatch, ChanceUse, ChanceUseSide, TableSide, PassOption, PassBlock, PointSteal;

/// État d'une partie : joueurs (dans l'ordre autour de la table), points,
/// bombes, cartes Chance gardées et gagnant.
/// Les règles elles-mêmes sont dans [GameTable].
class GameSessionController extends ChangeNotifier {
  final List<GamePlayer> _players = [];
  GamePlayer? _winner;
  bool _aperoMode = false;

  /// Joueurs exclus de la manche EN COURS uniquement
  /// (pénalité "touché avant le GO"). Vidé à la fin de chaque manche.
  final Set<String> _excludedThisRoundIds = {};

  /// Joueurs dans l'ordre autour de la table (sens des aiguilles d'une montre).
  List<GamePlayer> get players => List.unmodifiable(_players);

  /// Mode Apéro : le gagnant de chaque manche distribue une gorgée.
  bool get aperoMode => _aperoMode;

  /// Noms des joueurs (pour relancer une partie avec la même équipe).
  List<String> get playerNames => _players.map((p) => p.name).toList();

  /// Joueurs encore en course (non éliminés).
  List<GamePlayer> get activePlayers => _players.where((p) => !p.isEliminated).toList();

  /// Joueurs pouvant attraper une carte sur la manche en cours :
  /// ni éliminés, ni exclus de la manche (touche anticipée).
  /// Avec 1 ou 2 bombes, un joueur joue normalement.
  List<GamePlayer> get selectablePlayers =>
      _players.where((p) => !p.isEliminated && !_excludedThisRoundIds.contains(p.id)).toList();

  // ── Exclusions "touché avant le GO" ─────────────────────────

  Set<String> get excludedThisRoundIds => Set.unmodifiable(_excludedThisRoundIds);

  List<GamePlayer> get excludedThisRound =>
      _players.where((p) => _excludedThisRoundIds.contains(p.id)).toList();

  /// Joueurs pouvant encore répondre sur la manche en cours.
  List<GamePlayer> get eligiblePlayersThisRound => selectablePlayers;

  /// Exclut un ou plusieurs joueurs de la manche EN COURS
  /// (ne change pas de question, ne termine pas la manche).
  void excludeForCurrentRound(Set<String> playerIds) {
    _excludedThisRoundIds.addAll(playerIds);
    notifyListeners();
  }

  /// Annule l'exclusion d'un joueur (erreur de saisie).
  void reinstateForCurrentRound(String playerId) {
    _excludedThisRoundIds.remove(playerId);
    notifyListeners();
  }

  // ── Placement autour de la table ────────────────────────────

  /// Voisin encore en jeu à gauche / à droite (recalculé après chaque élimination).
  GamePlayer? neighborOf(String playerId, TableSide side) => GameTable.neighbor(_players, playerId, side);

  /// Destinataire d'une bombe transmise par [holderId] vers [side]
  /// (le voisin encore en jeu de ce côté).
  PassOption passOption(String holderId, TableSide side) => GameTable.passOption(_players, holderId, side);

  // ── Cycle de vie de la partie ───────────────────────────────

  GamePlayer? get winner => _winner;
  bool get hasWinner => _winner != null;

  /// Tous les joueurs ont été éliminés : la partie s'arrête sans gagnant.
  bool get everyoneEliminated => _players.isNotEmpty && activePlayers.isEmpty;

  /// La partie est terminée (gagnant ou plus personne en jeu).
  bool get isOver => hasWinner || everyoneEliminated;

  GamePlayer? playerById(String? id) {
    if (id == null) return null;
    for (final p in _players) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// [names] dans l'ordre où les joueurs sont assis autour de la table.
  void setPlayers(List<String> names, {bool aperoMode = false}) {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    _players
      ..clear()
      ..addAll(names.asMap().entries.map(
            (e) => GamePlayer(id: 'p${e.key}_$stamp', name: e.value.trim()),
          ));
    _aperoMode = aperoMode;
    _winner = null;
    _excludedThisRoundIds.clear();
    notifyListeners();
  }

  /// Adversaires à qui [thiefId] peut voler un point (en jeu, avec des points).
  List<GamePlayer> stealTargets(String thiefId) => GameTable.stealTargets(_players, thiefId);

  /// Joue une carte « Vol de point » gardée d'une manche précédente (depuis
  /// la fiche de score, à tout moment), une fois le lancer fait : [hit] =
  /// réussi (le point est volé) ou raté (seule la carte est perdue).
  /// Renvoie false si ce n'est pas permis.
  bool stealPoint(String thiefId, String victimId, {required bool hit}) {
    final next = GameTable.applySteal(_players, PointSteal(thiefId, victimId, hit: hit));
    if (next == null) return false;
    _players
      ..clear()
      ..addAll(next);
    _winner ??= GameTable.winnerOf(_players);
    notifyListeners();
    return true;
  }

  void applyRoundResult(RoundOutcome outcome) {
    final next = GameTable.applyRound(_players, outcome, excludedIds: _excludedThisRoundIds);
    _players
      ..clear()
      ..addAll(next);

    // La pénalité "touché avant le GO" ne dure qu'une manche.
    _excludedThisRoundIds.clear();

    // Victoire : premier à 5 points, ou dernier joueur encore en jeu.
    _winner ??= GameTable.winnerOf(_players);

    notifyListeners();
  }

  void reset() {
    _players.clear();
    _winner = null;
    _excludedThisRoundIds.clear();
    notifyListeners();
  }
}
