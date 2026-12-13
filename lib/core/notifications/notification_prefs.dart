import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:touchly/core/notifications/reminder_planner.dart';

/// Choix du joueur pour les notifications (enregistrés sur le téléphone).
///
/// Tout est désactivé tant que le joueur n'a pas dit oui : Apple exige un
/// accord explicite pour les notifications promotionnelles (règle 4.5.4),
/// et chaque type se coupe dans Règles & paramètres.
class NotificationPrefs {
  final bool news; // nouveaux thèmes et annonces (envoyés par Firebase)
  final bool championship; // championnat en cours
  final bool comeback; // petits rappels pour rejouer

  const NotificationPrefs({this.news = false, this.championship = false, this.comeback = false});

  static const allOn = NotificationPrefs(news: true, championship: true, comeback: true);

  bool get any => news || championship || comeback;

  NotificationPrefs copyWith({bool? news, bool? championship, bool? comeback}) => NotificationPrefs(
        news: news ?? this.news,
        championship: championship ?? this.championship,
        comeback: comeback ?? this.comeback,
      );
}

class NotificationStore {
  NotificationStore._();

  static const _kNews = 'touchly.notif.news';
  static const _kChampionship = 'touchly.notif.championship';
  static const _kComeback = 'touchly.notif.comeback';
  static const _kAskCount = 'touchly.notif.ask_count';
  static const _kLastAsk = 'touchly.notif.last_ask';
  static const _kHomeVisits = 'touchly.notif.home_visits';
  static const _kOsAsked = 'touchly.notif.os_asked';
  static const _kContext = 'touchly.notif.context';

  static Future<NotificationPrefs> read() async {
    try {
      final p = await SharedPreferences.getInstance();
      return NotificationPrefs(
        news: p.getBool(_kNews) ?? false,
        championship: p.getBool(_kChampionship) ?? false,
        comeback: p.getBool(_kComeback) ?? false,
      );
    } catch (_) {
      return const NotificationPrefs();
    }
  }

  static Future<void> write(NotificationPrefs prefs) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kNews, prefs.news);
      await p.setBool(_kChampionship, prefs.championship);
      await p.setBool(_kComeback, prefs.comeback);
    } catch (_) {}
  }

  // ── Proposition d'activer les notifications ──
  static Future<int> askCount() async {
    try {
      return (await SharedPreferences.getInstance()).getInt(_kAskCount) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<DateTime?> lastAsk() async {
    try {
      final ms = (await SharedPreferences.getInstance()).getInt(_kLastAsk);
      return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      return null;
    }
  }

  static Future<void> markAsked() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kAskCount, (p.getInt(_kAskCount) ?? 0) + 1);
      await p.setInt(_kLastAsk, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// La demande du système (iOS / Android 13+) a-t-elle déjà été affichée ?
  static Future<bool> osAsked() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_kOsAsked) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markOsAsked() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_kOsAsked, true);
    } catch (_) {}
  }

  /// Nombre d'affichages de l'accueil (la proposition n'arrive pas au tout premier).
  static Future<int> bumpHomeVisits() async {
    try {
      final p = await SharedPreferences.getInstance();
      final n = (p.getInt(_kHomeVisits) ?? 0) + 1;
      await p.setInt(_kHomeVisits, n);
      return n;
    } catch (_) {
      return 0;
    }
  }

  // ── Ce que l'appli sait du joueur (pour écrire les rappels) ──
  static Future<ReminderContext> readContext() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_kContext);
      return raw == null ? ReminderContext.empty : ReminderContext.fromJson(jsonDecode(raw));
    } catch (_) {
      return ReminderContext.empty;
    }
  }

  static Future<void> writeContext(ReminderContext? context) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (context == null) {
        await p.remove(_kContext);
      } else {
        await p.setString(_kContext, jsonEncode(context.toJson()));
      }
    } catch (_) {}
  }

  /// Suppression du compte : on repart de zéro sur ce téléphone.
  static Future<void> reset() async {
    try {
      final p = await SharedPreferences.getInstance();
      for (final k in [_kNews, _kChampionship, _kComeback, _kAskCount, _kLastAsk, _kHomeVisits, _kContext]) {
        await p.remove(k);
      }
    } catch (_) {}
  }
}
