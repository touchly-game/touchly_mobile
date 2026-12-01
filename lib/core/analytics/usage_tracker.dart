import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/analytics/usage_session_log.dart';

/// Mesure du temps d'utilisation de l'appli (statistiques globales).
///
/// Démarré une fois dans main.dart. Suit le cycle de vie de l'appli
/// (premier plan / arrière-plan), note un "signe de vie" toutes les 30 s
/// et envoie les sessions terminées à Supabase (`record_app_sessions`).
/// Aucune donnée n'est lisible depuis l'appli : les chiffres se
/// consultent dans Supabase (schéma `analytics`).
class UsageTracker with WidgetsBindingObserver {
  UsageTracker._();
  static final UsageTracker instance = UsageTracker._();

  static const _heartbeatEvery = Duration(seconds: 30);

  final UsageSessionLog _log = UsageSessionLog(
    store: _PrefsUsageStore(),
    newId: _uuidV4,
    platform: _platform(),
  );

  Timer? _heartbeat;
  bool _started = false;
  bool _foreground = false;
  bool _flushing = false;
  StreamSubscription<AuthState>? _authSub;

  /// À appeler une seule fois, après Supabase.initialize().
  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);

    // Sessions en attente envoyées dès qu'un compte est connecté.
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn || data.event == AuthChangeEvent.initialSession) _flush();
    });

    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) _onForeground();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _onForeground();
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _onBackground();
      case AppLifecycleState.inactive:
        break; // transitoire (volet de notifications, sélecteur d'applis…)
    }
  }

  Future<void> _onForeground() async {
    if (_foreground) return;
    _foreground = true;
    try {
      await _log.onForeground();
    } catch (e) {
      debugPrint('Usage — début de session : $e');
    }
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(_heartbeatEvery, (_) => _log.heartbeat().catchError((Object e) {
          debugPrint('Usage — signe de vie : $e');
        }));
    _flush();
  }

  Future<void> _onBackground() async {
    if (!_foreground) return;
    _foreground = false;
    _heartbeat?.cancel();
    _heartbeat = null;
    try {
      await _log.onBackground();
    } catch (e) {
      debugPrint('Usage — fin de session : $e');
    }
    _flush();
  }

  /// Envoi des sessions en attente (sans effet si personne n'est connecté
  /// ou sans réseau : elles restent sur le téléphone).
  Future<void> _flush() async {
    if (_flushing) return;
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) return;
    _flushing = true;
    try {
      await _log.flush((batch) async {
        try {
          await client.rpc('record_app_sessions', params: {'p_sessions': batch}).timeout(const Duration(seconds: 10));
          return true;
        } catch (e) {
          debugPrint('Usage — envoi reporté : $e');
          return false;
        }
      });
    } catch (e) {
      debugPrint('Usage — file d\'envoi : $e');
    } finally {
      _flushing = false;
    }
  }

  @visibleForTesting
  void stop() {
    WidgetsBinding.instance.removeObserver(this);
    _heartbeat?.cancel();
    _authSub?.cancel();
    _started = false;
    _foreground = false;
  }
}

String? _platform() {
  if (kIsWeb) return 'web';
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      return 'android';
    case TargetPlatform.iOS:
      return 'ios';
    case TargetPlatform.macOS:
      return 'macos';
    case TargetPlatform.windows:
      return 'windows';
    case TargetPlatform.linux:
      return 'linux';
    case TargetPlatform.fuchsia:
      return 'other';
  }
}

String _uuidV4() {
  final rnd = Random.secure();
  final b = List<int>.generate(16, (_) => rnd.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) => [for (var i = from; i < to; i++) b[i].toRadixString(16).padLeft(2, '0')].join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

class _PrefsUsageStore implements UsageStore {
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
