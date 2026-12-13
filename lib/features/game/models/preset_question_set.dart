import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/models/question.dart';

/// Questions préparées à l'avance pour le moteur de jeu
/// (utilisé par Touchly Mix : questions de plusieurs thèmes).
///
/// Le moteur les joue dans l'ordre donné, sans les recharger ni les
/// mélanger, et affiche le thème d'origine de chaque question.
class PresetQuestionSet {
  /// Questions dans l'ordre de jeu.
  final List<Question> questions;

  /// Thème d'origine de chaque question (clé = id de la question).
  final Map<String, AppTheme> originThemes;

  /// Thème possédé utilisé pour l'affichage et l'historique de la partie.
  final String sessionThemeId;

  /// Thèmes du mix (Touchly Mix) : la partie est enregistrée sur tous ces
  /// thèmes et rapporte des points proportionnels aux questions jouées.
  final List<String> mixThemeIds;

  const PresetQuestionSet({
    required this.questions,
    required this.originThemes,
    required this.sessionThemeId,
    this.mixThemeIds = const [],
  });

  bool get isMix => mixThemeIds.isNotEmpty;

  AppTheme? originOf(Question q) => originThemes[q.id];
}
