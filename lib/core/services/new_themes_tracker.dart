import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/models/app_theme.dart';

/// Repère les thèmes sortis depuis la dernière visite de la boutique.
///
/// Tout est stocké sur le téléphone (SharedPreferences), par compte :
///  - « vus » : thèmes déjà présents dans la boutique lors d'une visite ;
///  - « annoncés » : thèmes déjà présentés dans la fenêtre « Nouveau thème ».
///
/// Au tout premier passage, tous les thèmes existants sont considérés comme
/// vus : seuls les thèmes publiés ensuite seront signalés comme nouveaux.
class NewThemesTracker {
  NewThemesTracker._();
  static final instance = NewThemesTracker._();

  String get _uid => Supabase.instance.client.auth.currentUser?.id ?? 'anon';
  String get _seenKey => 'touchly.themes_seen.$_uid';
  String get _announcedKey => 'touchly.themes_announced.$_uid';

  /// Thèmes actifs ni vus ni possédés, dans l'ordre reçu (les plus récents d'abord).
  Future<List<AppTheme>> unseen(List<AppTheme> active, Set<String> ownedIds) async {
    if (active.isEmpty) return const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getStringList(_seenKey);
      if (seen == null) {
        await prefs.setStringList(_seenKey, active.map((t) => t.id).toList());
        return const [];
      }
      final s = seen.toSet();
      return active.where((t) => !s.contains(t.id) && !ownedIds.contains(t.id)).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Parmi [fresh], ceux qui n'ont pas encore été annoncés par la fenêtre.
  Future<List<AppTheme>> toAnnounce(List<AppTheme> fresh) async {
    if (fresh.isEmpty) return const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final done = (prefs.getStringList(_announcedKey) ?? const <String>[]).toSet();
      return fresh.where((t) => !done.contains(t.id)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> markAnnounced(Iterable<String> ids) => _add(_announcedKey, ids);

  /// Appelé à l'ouverture de la boutique : plus rien n'est « nouveau ».
  Future<void> markSeen(Iterable<String> ids) => _add(_seenKey, ids);

  Future<void> _add(String key, Iterable<String> ids) async {
    if (ids.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final set = (prefs.getStringList(key) ?? const <String>[]).toSet()..addAll(ids);
      await prefs.setStringList(key, set.toList());
    } catch (_) {
      // Sans stockage local, on ne signale simplement pas les nouveautés.
    }
  }
}
