import 'dart:math';

/// Répartition et ordre des questions d'une partie Touchly Mix.
///
/// Logique pure (sans Flutter ni Supabase) pour pouvoir être testée :
/// - chaque thème choisi est représenté si son stock le permet ;
/// - le reste est réparti selon le nombre de joueurs ayant choisi chaque
///   thème (pondération), sans jamais dépasser le stock d'un thème ;
/// - l'ordre évite deux questions d'affilée du même thème quand c'est possible ;
/// - aucune question n'est inventée ni dupliquée.
class MixAllocator {
  MixAllocator._();

  /// Nombre de questions par thème.
  ///
  /// [available] : questions disponibles par thème (après dédoublonnage).
  /// [weights]   : nombre de joueurs ayant choisi chaque thème.
  /// [target]    : nombre de questions souhaité pour la partie.
  static Map<String, int> quotas({
    required Map<String, int> available,
    required Map<String, int> weights,
    required int target,
    Random? random,
  }) {
    final rnd = random ?? Random();
    final themes = weights.keys.where((t) => (available[t] ?? 0) > 0).toList();
    final quotas = {for (final t in weights.keys) t: 0};
    if (themes.isEmpty || target <= 0) return quotas;

    final totalAvailable = themes.fold<int>(0, (s, t) => s + available[t]!);
    final n = min(target, totalAvailable);
    final totalWeight = themes.fold<int>(0, (s, t) => s + weights[t]!);

    // 1. Tous les thèmes représentés (les plus choisis d'abord si n est petit).
    final byWeight = [...themes]..shuffle(rnd);
    byWeight.sort((a, b) => weights[b]!.compareTo(weights[a]!));
    var assigned = 0;
    for (final t in byWeight) {
      if (assigned >= n) break;
      quotas[t] = 1;
      assigned++;
    }

    // 2. Le reste : au thème le plus "en retard" sur sa part idéale.
    while (assigned < n) {
      String? best;
      var bestDeficit = double.negativeInfinity;
      for (final t in byWeight) {
        if (quotas[t]! >= available[t]!) continue;
        final ideal = n * weights[t]! / totalWeight;
        final deficit = ideal - quotas[t]!;
        if (deficit > bestDeficit) {
          bestDeficit = deficit;
          best = t;
        }
      }
      if (best == null) break; // plus de stock nulle part
      quotas[best] = quotas[best]! + 1;
      assigned++;
    }
    return quotas;
  }

  /// Ordre des thèmes question par question.
  ///
  /// À chaque question, on choisit le thème le plus "en retard" sur sa part
  /// (répartition régulière sur toute la partie : un thème rare n'est pas
  /// regroupé au début), parmi ceux qui laissent encore possible un ordre
  /// sans deux questions d'affilée du même thème. Si les répétitions sont
  /// inévitables (un thème ultra-majoritaire), elles sont étalées au mieux.
  static List<String> sequence(Map<String, int> quotas, {Random? random}) {
    final rnd = random ?? Random();
    final remaining = Map<String, int>.from(quotas)..removeWhere((_, v) => v <= 0);
    final planned = Map<String, int>.from(remaining);
    final placed = {for (final t in remaining.keys) t: 0};
    final total = remaining.values.fold<int>(0, (s, v) => s + v);
    final order = <String>[];
    String? previous;

    // Reste-t-il un ordre sans répétition si on joue [pick] maintenant ?
    bool keepsFeasible(String pick, int slotsLeft) {
      final after = slotsLeft - 1;
      for (final e in remaining.entries) {
        final count = e.key == pick ? e.value - 1 : e.value;
        final limit = e.key == pick ? after ~/ 2 : (after + 1) ~/ 2;
        if (count > limit) return false;
      }
      return true;
    }

    double deficit(String t, int step) => (step + 1) * planned[t]! / total - placed[t]!;

    for (var step = 0; step < total; step++) {
      final slotsLeft = total - step;
      final candidates = remaining.keys.where((t) => remaining[t]! > 0).toList()..shuffle(rnd);
      var pool = candidates.where((t) => t != previous && keepsFeasible(t, slotsLeft)).toList();
      if (pool.isEmpty) pool = candidates; // répétition inévitable

      pool.sort((a, b) {
        final byDeficit = deficit(b, step).compareTo(deficit(a, step));
        if (byDeficit != 0) return byDeficit;
        return (a == previous ? 1 : 0) - (b == previous ? 1 : 0);
      });
      final pick = pool.first;
      order.add(pick);
      remaining[pick] = remaining[pick]! - 1;
      placed[pick] = placed[pick]! + 1;
      previous = pick;
    }
    return order;
  }

  /// Construit la liste finale : chaque pool est déjà mélangé et dédoublonné.
  static List<MapEntry<String, T>> build<T>({
    required Map<String, List<T>> pools,
    required Map<String, int> weights,
    required int target,
    Random? random,
  }) {
    final q = quotas(
      available: {for (final e in pools.entries) e.key: e.value.length},
      weights: weights,
      target: target,
      random: random,
    );
    final cursors = {for (final t in pools.keys) t: 0};
    final result = <MapEntry<String, T>>[];
    for (final theme in sequence(q, random: random)) {
      final index = cursors[theme]!;
      result.add(MapEntry(theme, pools[theme]![index]));
      cursors[theme] = index + 1;
    }
    return result;
  }
}
