import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/models/question.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/game/models/preset_question_set.dart';
import 'package:touchly/features/mix/data/mix_allocator.dart';

/// Résultat de la génération d'une partie Touchly Mix.
class MixResult {
  /// Partie prête à jouer (null si aucune question disponible ou erreur).
  final PresetQuestionSet? questionSet;

  /// Nombre de questions par thème dans la partie.
  final Map<String, int> perTheme;

  /// Thèmes choisis qui n'ont aucune question disponible.
  final List<AppTheme> emptyThemes;

  /// Thèmes moins représentés que prévu faute de questions disponibles.
  final List<AppTheme> shortThemes;

  /// Erreur réseau éventuelle.
  final bool networkError;

  const MixResult({
    required this.questionSet,
    required this.perTheme,
    this.emptyThemes = const [],
    this.shortThemes = const [],
    this.networkError = false,
  });

  int get questionCount => questionSet?.questions.length ?? 0;

  /// Moins de questions qu'une partie complète (15).
  bool get isShort => questionCount < EconomyRules.questionsPerGame;

  /// Faut-il prévenir les joueurs avant de lancer ?
  bool get needsWarning => isShort || emptyThemes.isNotEmpty || shortThemes.isNotEmpty;
}

/// Génère une partie multithème à partir des choix des joueurs.
///
/// - Uniquement les questions débloquées (RPC `get_playable_questions`) ;
/// - jamais de questions d'un thème non choisi ;
/// - pas de doublons (même id ou même énoncé dans deux thèmes) ;
/// - répartition pondérée par le nombre de joueurs par thème ;
/// - aucune question inventée ni dupliquée pour "remplir".
class MixGameBuilder {
  MixGameBuilder._();

  static Future<MixResult> build(List<AppTheme> picks, {Random? random}) async {
    final rnd = random ?? Random();
    final themes = <String, AppTheme>{for (final t in picks) t.id: t};
    final weights = <String, int>{};
    for (final t in picks) {
      weights[t.id] = (weights[t.id] ?? 0) + 1;
    }

    // 1. Questions débloquées de chaque thème choisi (en parallèle).
    final Map<String, List<Question>> raw = {};
    try {
      final lists = await Future.wait(
        themes.keys.map(EconomyRepository.instance.fetchPlayableQuestions),
      );
      var i = 0;
      for (final id in themes.keys) {
        raw[id] = lists[i++];
      }
    } catch (e) {
      debugPrint('Touchly Mix — chargement des questions : $e');
      return const MixResult(questionSet: null, perTheme: {}, networkError: true);
    }

    // 2. Mélange + dédoublonnage (id et énoncé) entre les thèmes.
    final seenIds = <String>{};
    final seenTexts = <String>{};
    final pools = <String, List<Question>>{};
    for (final id in themes.keys) {
      final shuffled = [...raw[id]!]..shuffle(rnd);
      pools[id] = [
        for (final q in shuffled)
          if (seenIds.add(q.id) & seenTexts.add(_normalize(q.questionText))) q,
      ];
    }

    // 3. Répartition pondérée + ordre sans répétitions.
    final plan = MixAllocator.build<Question>(
      pools: pools,
      weights: weights,
      target: EconomyRules.questionsPerGame,
      random: rnd,
    );

    final perTheme = <String, int>{};
    for (final e in plan) {
      perTheme[e.key] = (perTheme[e.key] ?? 0) + 1;
    }

    final emptyThemes = [
      for (final id in themes.keys)
        if (pools[id]!.isEmpty) themes[id]!,
    ];

    // Thème "court" : il a donné toutes ses questions et reste sous sa part.
    final totalWeight = weights.values.fold<int>(0, (s, w) => s + w);
    final shortThemes = [
      for (final id in themes.keys)
        if (pools[id]!.isNotEmpty &&
            (perTheme[id] ?? 0) >= pools[id]!.length &&
            (perTheme[id] ?? 0) < (plan.length * weights[id]! / totalWeight).floor())
          themes[id]!,
    ];

    if (plan.isEmpty) {
      return MixResult(questionSet: null, perTheme: perTheme, emptyThemes: emptyThemes);
    }

    // Thème affiché pour la partie : le mieux fourni (les points, eux,
    // sont calculés par le serveur sur l'ensemble des thèmes du mix).
    final sessionThemeId =
        pools.entries.reduce((a, b) => a.value.length >= b.value.length ? a : b).key;

    return MixResult(
      questionSet: PresetQuestionSet(
        questions: [for (final e in plan) e.value],
        originThemes: {for (final e in plan) e.value.id: themes[e.key]!},
        sessionThemeId: sessionThemeId,
        mixThemeIds: themes.keys.toList(),
      ),
      perTheme: perTheme,
      emptyThemes: emptyThemes,
      shortThemes: shortThemes,
    );
  }

  static String _normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9àâäéèêëîïôöùûüç]+'), ' ').trim();
}
