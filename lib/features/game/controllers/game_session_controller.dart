import 'package:flutter/foundation.dart';
import 'package:touchly/features/game/models/game_player.dart';

/// Résultat d'une manche, tel que saisi par le maître du jeu dans le
/// popup de fin de manche. Les annulations/redirections de bombes via
/// une carte Chance sont déjà résolues côté UI : `finalBombPlayerIds`
/// contient la liste définitive des joueurs qui reçoivent une bombe.
///
/// La touche anticipée ("avant le GO") n'est pas un résultat de manche :
/// c'est un événement en cours de manche, géré via `excludeForCurrentRound()`.
class RoundOutcome {
  final String? correctPlayerId;
  final List<String> finalBombPlayerIds;

  const RoundOutcome({
    this.correctPlayerId,
    this.finalBombPlayerIds = const [],
  });
}

class GameSessionController extends ChangeNotifier {
  final List<GamePlayer> _players = [];
  GamePlayer? _winner;
  bool _aperoMode = false;

  /// Joueurs exclus de la manche EN COURS uniquement
  /// (pénalité "touché avant le GO"). Vidé à la fin de chaque manche.
  final Set<String> _excludedThisRoundIds = {};

  List<GamePlayer> get players => List.unmodifiable(_players);

  /// Mode Apéro : le gagnant de chaque manche distribue une gorgée.
  bool get aperoMode => _aperoMode;

  /// Noms des joueurs (pour relancer une partie avec la même équipe).
  List<String> get playerNames => _players.map((p) => p.name).toList();

  /// Joueurs encore en course (non éliminés).
  List<GamePlayer> get activePlayers =>
      _players.where((p) => !p.isEliminated).toList();

  /// Joueurs sélectionnables dans le popup de fin de manche :
  /// ni éliminés, ni en train de "passer" leur tour (bombe),
  /// ni exclus de la manche en cours (touche anticipée).
  List<GamePlayer> get selectablePlayers => _players
      .where((p) =>
          !p.isEliminated &&
          !p.skipNextTurn &&
          !_excludedThisRoundIds.contains(p.id))
      .toList();

  /// Joueurs actuellement hors-jeu pour le tour en cours (bombe).
  List<GamePlayer> get skippingPlayers =>
      _players.where((p) => !p.isEliminated && p.skipNextTurn).toList();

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

  void applyRoundResult(RoundOutcome outcome) {
    // 1. Les joueurs qui ont "passé" ce tour reviennent au suivant.
    for (var i = 0; i < _players.length; i++) {
      if (_players[i].skipNextTurn) {
        _players[i] = _players[i].copyWith(skipNextTurn: false);
      }
    }

    // 2. Point pour la bonne réponse.
    final correctIdx = _players.indexWhere((p) => p.id == outcome.correctPlayerId);
    if (correctIdx != -1) {
      _players[correctIdx] =
          _players[correctIdx].copyWith(points: _players[correctIdx].points + 1);
    }

    // 3. Bombes (annulations/redirections déjà résolues côté UI).
    for (final id in outcome.finalBombPlayerIds) {
      final idx = _players.indexWhere((p) => p.id == id);
      if (idx == -1 || _players[idx].isEliminated) continue;
      final newBombs = _players[idx].bombs + 1;
      _players[idx] = _players[idx].copyWith(
        bombs: newBombs,
        // Éliminé à 3 bombes : inutile de lui faire "passer" un tour.
        skipNextTurn: newBombs < 3,
      );
    }

    // 4. La pénalité "touché avant le GO" ne dure qu'une manche.
    _excludedThisRoundIds.clear();

    // 5. Victoire : premier à 5 points, ou dernier joueur encore en jeu.
    final winners = _players.where((p) => p.isWinner && !p.isEliminated).toList();
    if (winners.isNotEmpty) {
      _winner = winners.first;
    } else {
      final alive = activePlayers;
      if (_players.length > 1 && alive.length == 1) _winner = alive.first;
    }

    notifyListeners();
  }

  void reset() {
    _players.clear();
    _winner = null;
    _excludedThisRoundIds.clear();
    notifyListeners();
  }
}
