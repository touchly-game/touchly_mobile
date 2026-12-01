import 'package:touchly/core/models/game_mode.dart';

/// Support visuel de la mise en place physique d'un mode de jeu.
/// Présentation uniquement : les règles restent dans game_mode_data.dart.
class GameModeSetup {
  /// Schéma de mise en place (dossier lib/assets/images/, déjà déclaré
  /// dans pubspec.yaml).
  final String assetPath;

  /// Légende courte sous le visuel (reprend les règles existantes).
  final String? caption;

  const GameModeSetup({required this.assetPath, this.caption});
}

/// Titre de l'étape du Mode Classique qui accueille le schéma.
const String kClassicSetupStepTitle = 'Mise en place';

const Map<GameModeId, GameModeSetup> kGameModeSetups = {
  GameModeId.classic: GameModeSetup(
    assetPath: 'lib/assets/images/classique.png',
  ),
  GameModeId.demineur: GameModeSetup(
    assetPath: 'lib/assets/images/demineur.png',
    caption: 'Les cartes Chance et Bombe sont mélangées et disposées au hasard, faces cachées, autour des réponses A/B/C.',
  ),
  GameModeId.pioche: GameModeSetup(
    assetPath: 'lib/assets/images/pioche.png',
    caption: 'Deux pioches à côté des réponses A/B/C : les Chance faces cachées, les Bombe visibles.',
  ),
  GameModeId.equipe: GameModeSetup(
    assetPath: 'lib/assets/images/equipe.png',
    caption: 'Les deux équipiers d\'un duo se placent du même côté de la table, face aux réponses A/B/C. '
        'Les cartes Chance et Bombe se disposent selon le mode choisi.',
  ),
};
