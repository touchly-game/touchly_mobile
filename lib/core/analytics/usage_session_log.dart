import 'dart:async';
import 'dart:convert';

/// Stockage clé/valeur du téléphone (SharedPreferences en production,
/// mémoire dans les tests).
abstract class UsageStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

/// Une session d'utilisation : le temps où l'appli est ouverte à l'écran.
class UsageSession {
  final String id;
  final DateTime start;
  DateTime lastSeen;

  UsageSession({required this.id, required this.start, required this.lastSeen});

  Duration get duration => lastSeen.difference(start);

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': start.toUtc().toIso8601String(),
        'last_seen': lastSeen.toUtc().toIso8601String(),
      };

  static UsageSession? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return UsageSession(
        id: m['id'] as String,
        start: DateTime.parse(m['start'] as String).toLocal(),
        lastSeen: DateTime.parse(m['last_seen'] as String).toLocal(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Logique des sessions, sans dépendance à Flutter (testable).
///
/// - Premier plan → une session démarre (ou continue si l'on revient
///   moins de [mergeGap] après l'avoir quittée).
/// - Toutes les 30 s, l'heure du "dernier signe de vie" est notée sur le
///   téléphone : si l'appli est tuée d'un coup, la session est close à
///   cette heure-là au lancement suivant.
/// - Arrière-plan → la session est placée dans la file d'envoi
///   (et pourra encore être prolongée en cas de retour rapide).
/// - La file est conservée hors-ligne et envoyée par lots.
class UsageSessionLog {
  static const mergeGap = Duration(seconds: 30);
  static const minDuration = Duration(seconds: 5);
  static const maxDuration = Duration(hours: 12);
  static const maxQueued = 300;
  static const batchSize = 100;

  static const currentKey = 'touchly.usage.current.v1';
  static const queueKey = 'touchly.usage.queue.v1';

  final UsageStore store;
  final String? platform;
  final DateTime Function() now;
  final String Function() newId;

  UsageSessionLog({
    required this.store,
    required this.newId,
    this.platform,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  UsageSession? _current;
  bool _restored = false;
  Future<void> _lock = Future.value();

  /// Exécute les opérations l'une après l'autre (les événements du cycle
  /// de vie peuvent s'enchaîner très vite).
  Future<T> _serial<T>(Future<T> Function() op) {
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

  Future<UsageSession?> _restore() async {
    if (!_restored) {
      _restored = true;
      _current ??= UsageSession.tryParse(await store.read(currentKey));
    }
    return _current;
  }

  Future<void> _saveCurrent() =>
      store.write(currentKey, _current == null ? null : jsonEncode(_current!.toJson()));

  /// L'appli passe (ou revient) au premier plan.
  Future<void> onForeground() => _serial(() async {
        final t = now();
        final c = await _restore();
        if (c != null) {
          final gap = t.difference(c.lastSeen);
          if (!gap.isNegative && gap <= mergeGap) {
            c.lastSeen = t; // retour rapide : même session
            await _saveCurrent();
            return;
          }
          await _enqueue(c); // session précédente close à son dernier signe de vie
        }
        _current = UsageSession(id: newId(), start: t, lastSeen: t);
        await _saveCurrent();
      });

  /// Toutes les 30 s pendant que l'appli est à l'écran.
  Future<void> heartbeat() => _serial(() async {
        final c = await _restore();
        if (c == null) return;
        c.lastSeen = now();
        await _saveCurrent();
      });

  /// L'appli passe en arrière-plan (ou se ferme).
  Future<void> onBackground() => _serial(() async {
        final c = await _restore();
        if (c == null) return;
        c.lastSeen = now();
        await _saveCurrent();
        await _enqueue(c);
      });

  // ── File d'envoi ───────────────────────────────────────────

  Future<Map<String, Map<String, dynamic>>> _readQueue() async {
    final raw = await store.read(queueKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return {for (final e in m.entries) e.key: Map<String, dynamic>.from(e.value as Map)};
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeQueue(Map<String, Map<String, dynamic>> q) =>
      store.write(queueKey, q.isEmpty ? null : jsonEncode(q));

  /// Ajoute ou met à jour la session dans la file (on garde la fin la
  /// plus tardive). Les sessions de moins de 5 s sont ignorées.
  Future<void> _enqueue(UsageSession s) async {
    var end = s.lastSeen;
    if (end.difference(s.start) > maxDuration) end = s.start.add(maxDuration);
    if (end.difference(s.start) < minDuration) return;

    final q = await _readQueue();
    final previous = q[s.id];
    if (previous != null && DateTime.parse(previous['ended_at'] as String).isAfter(end)) return;
    q[s.id] = {
      'id': s.id,
      'started_at': s.start.toUtc().toIso8601String(),
      'ended_at': end.toUtc().toIso8601String(),
      'utc_offset_minutes': s.start.timeZoneOffset.inMinutes,
      if (platform != null) 'platform': platform,
    };
    // File bornée (hors-ligne très long) : on garde les plus récentes.
    if (q.length > maxQueued) {
      final ordered = q.values.toList()..sort((a, b) => (a['started_at'] as String).compareTo(b['started_at'] as String));
      for (final old in ordered.take(q.length - maxQueued)) {
        q.remove(old['id']);
      }
    }
    await _writeQueue(q);
  }

  /// Sessions en attente d'envoi.
  Future<List<Map<String, dynamic>>> pending() => _serial(() async => (await _readQueue()).values.toList());

  /// Envoie la file par lots. [send] renvoie true si le serveur a bien
  /// reçu le lot. Une session prolongée pendant l'envoi reste dans la
  /// file avec sa nouvelle fin. Retourne le nombre de sessions envoyées.
  Future<int> flush(Future<bool> Function(List<Map<String, dynamic>> batch) send) async {
    final all = await pending();
    var sent = 0;
    for (var i = 0; i < all.length; i += batchSize) {
      final batch = all.sublist(i, i + batchSize > all.length ? all.length : i + batchSize);
      if (!await send(batch)) break;
      await _serial(() async {
        final q = await _readQueue();
        for (final s in batch) {
          final current = q[s['id']];
          if (current != null && current['ended_at'] == s['ended_at']) q.remove(s['id']);
        }
        await _writeQueue(q);
      });
      sent += batch.length;
    }
    return sent;
  }
}
