import 'package:flutter/widgets.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/features/game/controllers/game_session_controller.dart';

/// Ce que le moteur de jeu transmet quand une partie arrive à son terme
/// (gagnant, plus personne en jeu ou dernière question jouée).
/// Une partie quittée en cours de route ne produit jamais ces données.
class GameEndInfo {
  final AppTheme theme;
  final GameSessionController session;
  final int questionsPlayed;

  /// Partie serveur (`game_sessions`) si elle a pu être ouverte.
  final String? serverSessionId;

  const GameEndInfo({
    required this.theme,
    required this.session,
    required this.questionsPlayed,
    this.serverSessionId,
  });
}

/// Bloc supplémentaire affiché sur l'écran de fin de partie
/// (ex. : validation de la manche de championnat).
typedef GameEndBuilder = Widget Function(BuildContext context, GameEndInfo info);
