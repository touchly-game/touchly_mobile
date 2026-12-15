import 'package:flutter/material.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/features/championship/data/pending_round_queue.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/pages/championship_launch_page.dart';
import 'package:touchly/features/championship/widgets/championship_round_result.dart';
import 'package:touchly/features/game/controllers/game_session_controller.dart';
import 'package:touchly/features/game/pages/game_play_page.dart';
import 'package:touchly/features/mix/pages/touchly_mix_page.dart';

/// Lance une manche de championnat avec le moteur de jeu existant
/// (thème classique ou Touchly Mix) : aucune logique de jeu dupliquée.
class ChampionshipLauncher {
  ChampionshipLauncher._();

  /// Prépare la manche (numéro attendu, joueurs présents, identifiant unique).
  /// Avec [keepOrder], [present] est déjà dans l'ordre des places choisi
  /// sur le plan de table ; sinon, ordre d'inscription au championnat.
  static ChampionshipRoundDraft draftFor(
    Championship c, {
    required List<ChampionshipPlayer> present,
    required bool isMix,
    AppTheme? theme,
    bool keepOrder = false,
  }) {
    final ordered = keepOrder ? [...present] : ([...present]..sort((a, b) => a.position.compareTo(b.position)));
    return ChampionshipRoundDraft(
      championshipId: c.id,
      championshipName: c.name,
      championshipEmoji: c.emoji,
      colorIndex: c.colorIndex,
      clientRoundId: newUuidV4(),
      expectedRoundNumber: c.nextRoundNumber,
      presentPlayers: ordered,
      allPlayers: c.players,
      isMix: isMix,
      themeId: isMix ? null : theme?.id,
      themeLabel: isMix ? 'Touchly Mix' : theme?.name,
    );
  }

  /// Partie classique sur un thème.
  static Widget gamePage({required ChampionshipRoundDraft draft, required AppTheme theme, required bool aperoMode}) {
    final session = GameSessionController()..setPlayers(draft.presentNames, aperoMode: aperoMode);
    return GamePlayPage(
      theme: theme,
      session: session,
      contextBadge: draft.badge,
      replayLabel: 'Manche suivante',
      endExtraBuilder: (context, info) => ChampionshipRoundResultCard(draft: draft, info: info),
      replayBuilder: (_) => ChampionshipLaunchPage(
        championshipId: draft.championshipId,
        initialTheme: theme,
        initialAperoMode: aperoMode,
        initialPresentIds: [for (final p in draft.presentPlayers) p.id],
      ),
    );
  }

  /// Manche en Touchly Mix : chacun choisit son thème, puis même moteur.
  static Widget mixPage({required ChampionshipRoundDraft draft, required bool aperoMode}) {
    return TouchlyMixPage(
      playerNames: draft.presentNames,
      aperoMode: aperoMode,
      contextBadge: draft.badge,
      replayLabel: 'Manche suivante',
      endExtraBuilder: (context, info) => ChampionshipRoundResultCard(draft: draft, info: info),
      replayBuilder: (_) => ChampionshipLaunchPage(
        championshipId: draft.championshipId,
        initialMix: true,
        initialAperoMode: aperoMode,
        initialPresentIds: [for (final p in draft.presentPlayers) p.id],
      ),
    );
  }
}
