import 'dart:async';
import 'dart:convert';
import 'dart:math';

/// Stockage clé/valeur minimal (SharedPreferences en production,
/// mémoire dans les tests).
abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

/// Manche terminée en attente d'envoi au serveur.
///
/// Elle est écrite sur le téléphone AVANT l'appel réseau, puis retirée
/// une fois confirmée : une coupure réseau ou une fermeture de l'app au
/// mauvais moment ne fait jamais perdre une manche. Le renvoi est sans
/// risque : le serveur reconnaît la manche grâce à [clientRoundId].
class PendingRound {
  final String userId;
  final String championshipId;
  final String clientRoundId;
  final List<Map<String, dynamic>> scores;
  final bool isMix;
  final String? themeId;
  final String? themeLabel;
  final String? gameSessionId;
  final int? questionsPlayed;
  final DateTime createdAt;

  const PendingRound({
    required this.userId,
    required this.championshipId,
    required this.clientRoundId,
    required this.scores,
    required this.isMix,
    required this.createdAt,
    this.themeId,
    this.themeLabel,
    this.gameSessionId,
    this.questionsPlayed,
  });

  PendingRound withCreatedAt(DateTime date) => PendingRound(
        userId: userId,
        championshipId: championshipId,
        clientRoundId: clientRoundId,
        scores: scores,
        isMix: isMix,
        createdAt: date,
        themeId: themeId,
        themeLabel: themeLabel,
        gameSessionId: gameSessionId,
        questionsPlayed: questionsPlayed,
      );

  /// Paramètres de la fonction SQL `record_championship_round`.
  Map<String, dynamic> toRpcParams() => {
        'p_championship_id': championshipId,
        'p_client_round_id': clientRoundId,
        'p_scores': scores,
        'p_mode': isMix ? 'mix' : 'classic',
        'p_theme_id': themeId,
        'p_theme_label': themeLabel,
        'p_game_session_id': gameSessionId,
        'p_questions_played': questionsPlayed,
      };

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'championship_id': championshipId,
        'client_round_id': clientRoundId,
        'scores': scores,
        'is_mix': isMix,
        'theme_id': themeId,
        'theme_label': themeLabel,
        'game_session_id': gameSessionId,
        'questions_played': questionsPlayed,
        'created_at': createdAt.toIso8601String(),
      };

  static PendingRound? tryParse(Object? raw) {
    if (raw is! Map) return null;
    try {
      final m = Map<String, dynamic>.from(raw);
      return PendingRound(
        userId: m['user_id'] as String,
        championshipId: m['championship_id'] as String,
        clientRoundId: m['client_round_id'] as String,
        scores: [for (final s in m['scores'] as List) Map<String, dynamic>.from(s as Map)],
        isMix: m['is_mix'] as bool? ?? false,
        themeId: m['theme_id'] as String?,
        themeLabel: m['theme_label'] as String?,
        gameSessionId: m['game_session_id'] as String?,
        questionsPlayed: m['questions_played'] as int?,
        createdAt: DateTime.tryParse(m['created_at'] as String? ?? '') ?? DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Résultat d'un envoi au serveur.
enum SendOutcome {
  /// Enregistrée (ou déjà enregistrée) : on la retire de la file.
  recorded,

  /// Refusée définitivement (championnat terminé, supprimé…) : on la retire.
  rejected,

  /// Problème réseau / session : on la garde pour plus tard.
  retryLater,
}

/// File des manches en attente, persistée sur le téléphone.
class PendingRoundQueue {
  static const storageKey = 'touchly.championship.pending_rounds.v1';

  final KeyValueStore store;
  PendingRoundQueue(this.store);

  Future<void> _lock = Future.value();

  /// Exécute [op] sans chevauchement (lecture-modification-écriture).
  Future<T> _synchronized<T>(Future<T> Function() op) {
    final completer = Completer<T>();
    final previous = _lock;
    _lock = completer.future.then((_) {}, onError: (_) {});
    previous.whenComplete(() async {
      try {
        completer.complete(await op());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<List<PendingRound>> _readAll() async {
    final raw = await store.read(storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list.map(PendingRound.tryParse).whereType<PendingRound>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeAll(List<PendingRound> rounds) =>
      store.write(storageKey, rounds.isEmpty ? null : jsonEncode([for (final r in rounds) r.toJson()]));

  /// Ajoute (ou remplace) une manche en attente. Une manche renvoyée
  /// garde sa place d'origine dans l'ordre des manches jouées.
  Future<void> add(PendingRound round) => _synchronized(() async {
        final all = await _readAll();
        final previous = all.where((r) => r.clientRoundId == round.clientRoundId).toList();
        all.removeWhere((r) => r.clientRoundId == round.clientRoundId);
        all.add(previous.isEmpty ? round : round.withCreatedAt(previous.first.createdAt));
        await _writeAll(all);
      });

  Future<void> remove(String clientRoundId) => _synchronized(() async {
        final all = await _readAll();
        final before = all.length;
        all.removeWhere((r) => r.clientRoundId == clientRoundId);
        if (all.length != before) await _writeAll(all);
      });

  /// Manches en attente du compte [userId] (les autres comptes du même
  /// téléphone gardent les leurs).
  Future<List<PendingRound>> pendingFor(String userId) async {
    final all = await _synchronized(_readAll);
    return all.where((r) => r.userId == userId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  /// Renvoie les manches en attente du compte, dans l'ordre où elles ont
  /// été jouées. S'arrête au premier problème réseau.
  /// Retourne le nombre de manches confirmées.
  Future<int> flush(String userId, Future<SendOutcome> Function(PendingRound) send) async {
    var recorded = 0;
    for (final r in await pendingFor(userId)) {
      final outcome = await send(r);
      if (outcome == SendOutcome.retryLater) break;
      await remove(r.clientRoundId);
      if (outcome == SendOutcome.recorded) recorded++;
    }
    return recorded;
  }
}

/// Identifiant UUID v4 (aléatoire cryptographique), sans dépendance.
String newUuidV4([Random? random]) {
  final rnd = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => rnd.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) =>
      [for (var i = from; i < to; i++) b[i].toRadixString(16).padLeft(2, '0')].join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}
