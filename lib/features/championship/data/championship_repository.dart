import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/features/championship/data/pending_round_queue.dart';
import 'package:touchly/features/championship/models/championship.dart';

/// Accès aux championnats (Supabase).
///
/// - Lecture : tables protégées par RLS (seulement ses propres championnats).
/// - Écriture : uniquement via les fonctions SQL sécurisées
///   (création, validation de manche, renommage, fin, suppression).
/// - Validation d'une manche : écrite d'abord sur le téléphone, puis
///   envoyée ; renvoyée automatiquement plus tard en cas de coupure.
class ChampionshipRepository {
  ChampionshipRepository._();
  static final ChampionshipRepository instance = ChampionshipRepository._();

  static const _timeout = Duration(seconds: 15);
  static const _listSelect = '*, championship_players(*)';
  static const _fullSelect = '*, championship_players(*), championship_rounds(*, championship_round_scores(*))';

  SupabaseClient get _db => Supabase.instance.client;
  String? get _uid => _db.auth.currentUser?.id;

  final PendingRoundQueue _queue = PendingRoundQueue(_PrefsStore());
  Future<int>? _flushing;

  // ── Lecture ────────────────────────────────────────────────

  /// Tous les championnats du compte (les plus récents d'abord).
  /// Lève une exception en cas de problème réseau.
  Future<List<Championship>> fetchChampionships() async {
    if (_uid == null) return [];
    await flushPending();
    final rows = await _db
        .from('championships')
        .select(_listSelect)
        .order('updated_at', ascending: false)
        .timeout(_timeout);
    return [for (final r in rows) Championship.fromMap(Map<String, dynamic>.from(r))];
  }

  /// Un championnat complet (participants, manches et scores).
  Future<Championship?> fetchChampionship(String id) async {
    if (_uid == null) return null;
    await flushPending();
    final row = await _db.from('championships').select(_fullSelect).eq('id', id).maybeSingle().timeout(_timeout);
    return row == null ? null : Championship.fromMap(Map<String, dynamic>.from(row));
  }

  // ── Écriture ───────────────────────────────────────────────

  /// Crée le championnat et renvoie sa version complète.
  /// [requestId] : même valeur en cas de nouvel essai → pas de doublon.
  Future<Championship> create({
    required String name,
    required String emoji,
    required int colorIndex,
    required List<String> players,
    required String requestId,
  }) async {
    final id = await _call(() => _db.rpc('create_championship', params: {
          'p_name': name.trim(),
          'p_emoji': emoji,
          'p_color_index': colorIndex,
          'p_players': [for (final p in players) p.trim()],
          'p_client_request_id': requestId,
        }));
    final created = await fetchChampionship(id as String);
    if (created == null) throw const ChampionshipException('championship_not_found');
    return created;
  }

  Future<void> update(String id, {required String name, required String emoji, required int colorIndex}) =>
      _call(() => _db.rpc('update_championship', params: {
            'p_championship_id': id,
            'p_name': name.trim(),
            'p_emoji': emoji,
            'p_color_index': colorIndex,
          }));

  Future<void> renamePlayer(String playerId, String name) =>
      _call(() => _db.rpc('rename_championship_player', params: {'p_player_id': playerId, 'p_name': name.trim()}));

  Future<void> finish(String id) => _call(() => _db.rpc('finish_championship', params: {'p_championship_id': id}));

  Future<void> delete(String id) => _call(() => _db.rpc('delete_championship', params: {'p_championship_id': id}));

  // ── Validation d'une manche ────────────────────────────────

  /// Enregistre la manche qui vient de se terminer.
  /// Peut être rappelée sans risque : une manche n'est comptée qu'une fois.
  Future<RoundRecordResult> recordRound(
    ChampionshipRoundDraft draft,
    List<PlayerGameResult> results, {
    String? gameSessionId,
    int? questionsPlayed,
  }) async {
    final uid = _uid;
    if (uid == null) return const RoundRecordResult.rejected('not_authenticated');

    final pending = PendingRound(
      userId: uid,
      championshipId: draft.championshipId,
      clientRoundId: draft.clientRoundId,
      scores: draft.scoresPayload(results),
      isMix: draft.isMix,
      themeId: draft.themeId,
      themeLabel: draft.themeLabel,
      gameSessionId: gameSessionId,
      questionsPlayed: questionsPlayed,
      createdAt: DateTime.now(),
    );

    // 1. Sauvegarde locale d'abord (survit à une fermeture de l'app).
    await _queue.add(pending);

    // 2. Envoi au serveur.
    final res = await _send(pending);
    if (res.outcome != SendOutcome.retryLater) await _queue.remove(pending.clientRoundId);
    return res;
  }

  /// Renvoie les manches restées sur le téléphone (réseau coupé, app
  /// fermée pendant l'envoi…). Appelé automatiquement à chaque lecture.
  Future<int> flushPending() {
    final uid = _uid;
    if (uid == null) return Future.value(0);
    return _flushing ??= _queue
        .flush(uid, (r) async => (await _send(r)).outcome)
        .catchError((Object e) {
      debugPrint('Championnat — renvoi des manches : $e');
      return 0;
    }).whenComplete(() => _flushing = null);
  }

  /// Nombre de manches en attente d'envoi pour ce compte.
  Future<int> pendingCount() async {
    final uid = _uid;
    if (uid == null) return 0;
    return (await _queue.pendingFor(uid)).length;
  }

  Future<RoundRecordResult> _send(PendingRound r) async {
    try {
      final res = await _db.rpc('record_championship_round', params: r.toRpcParams()).timeout(_timeout);
      final map = Map<String, dynamic>.from(res as Map);
      return RoundRecordResult.saved(
        round: ChampionshipRound.fromMap(Map<String, dynamic>.from(map['round'] as Map)),
        alreadyRecorded: map['already_recorded'] == true,
        roundsPlayed: (map['rounds_played'] as num?)?.toInt() ?? 0,
        totalPoints: (map['total_points'] as num?)?.toInt() ?? 0,
      );
    } on PostgrestException catch (e) {
      final code = ChampionshipException.codeOf(e);
      if (code != null && code != 'not_authenticated') return RoundRecordResult.rejected(code);
      debugPrint('record_championship_round (réessai plus tard) : ${e.message}');
      return const RoundRecordResult.queued();
    } catch (e) {
      debugPrint('record_championship_round (réessai plus tard) : $e');
      return const RoundRecordResult.queued();
    }
  }

  Future<dynamic> _call(Future<dynamic> Function() op) async {
    try {
      return await op().timeout(_timeout);
    } on PostgrestException catch (e) {
      throw ChampionshipException(ChampionshipException.codeOf(e) ?? 'network');
    } on ChampionshipException {
      rethrow;
    } catch (e) {
      debugPrint('Championnat : $e');
      throw const ChampionshipException('network');
    }
  }
}

/// Résultat de la validation d'une manche.
class RoundRecordResult {
  final SendOutcome outcome;
  final ChampionshipRound? round;
  final bool alreadyRecorded;
  final int roundsPlayed;
  final int totalPoints;
  final String? errorCode;

  const RoundRecordResult.saved({
    required ChampionshipRound this.round,
    required this.alreadyRecorded,
    required this.roundsPlayed,
    required this.totalPoints,
  })  : outcome = SendOutcome.recorded,
        errorCode = null;

  /// Gardée sur le téléphone, envoyée dès que possible.
  const RoundRecordResult.queued()
      : outcome = SendOutcome.retryLater,
        round = null,
        alreadyRecorded = false,
        roundsPlayed = 0,
        totalPoints = 0,
        errorCode = null;

  const RoundRecordResult.rejected(String this.errorCode)
      : outcome = SendOutcome.rejected,
        round = null,
        alreadyRecorded = false,
        roundsPlayed = 0,
        totalPoints = 0;
}

class ChampionshipException implements Exception {
  final String code;
  const ChampionshipException(this.code);

  static const _known = {
    'not_authenticated',
    'championship_not_found',
    'championship_finished',
    'championship_invalid_name',
    'championship_invalid_players',
    'championship_duplicate_players',
    'championship_invalid_scores',
    'championship_invalid_round',
    'championship_game_already_recorded',
    'championship_limit',
  };

  /// Code métier levé par les fonctions SQL (null = erreur technique).
  static String? codeOf(PostgrestException e) {
    for (final c in _known) {
      if (e.message.contains(c)) return c;
    }
    return null;
  }

  String get message => messageFor(code);

  static String messageFor(String code) {
    switch (code) {
      case 'championship_not_found':
        return 'Ce championnat est introuvable (il a peut-être été supprimé).';
      case 'championship_finished':
        return 'Ce championnat est terminé : il ne peut plus être modifié.';
      case 'championship_invalid_name':
        return 'Donne un nom à ton championnat (40 caractères max).';
      case 'championship_invalid_players':
        return 'Il faut entre 2 et 8 participants, avec un prénom chacun.';
      case 'championship_duplicate_players':
        return 'Deux participants ont le même prénom : ajoute une initiale pour les distinguer.';
      case 'championship_invalid_scores':
      case 'championship_invalid_round':
        return 'Les résultats de cette partie sont incomplets : la manche n\'a pas été comptée.';
      case 'championship_game_already_recorded':
        return 'Cette partie est déjà comptée dans un championnat.';
      case 'championship_limit':
        return 'Tu as atteint le nombre maximum de championnats. Supprimes-en un ancien.';
      case 'not_authenticated':
        return 'Connecte-toi pour utiliser les championnats.';
      default:
        return 'Connexion impossible. Vérifie ta connexion puis réessaie.';
    }
  }

  @override
  String toString() => 'ChampionshipException($code)';
}

class _PrefsStore implements KeyValueStore {
  @override
  Future<String?> read(String key) async => (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String key, String? value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, value);
    }
  }
}
