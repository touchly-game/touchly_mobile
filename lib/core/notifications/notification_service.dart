import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:touchly/core/notifications/notification_prefs.dart';
import 'package:touchly/core/notifications/reminder_planner.dart';

/// État de l'autorisation « notifications » sur le téléphone.
enum NotificationPermission { granted, notAsked, denied }

/// Tout le système de notifications de Touchly.
///
/// - **Rappels** (championnat en cours, « reviens jouer ») : calculés et
///   programmés sur le téléphone, sans serveur. Recalculés à chaque
///   ouverture : un joueur actif ne les reçoit jamais.
/// - **Nouveautés** (nouveaux thèmes, annonces) : envoyées par Firebase
///   Cloud Messaging au sujet « nouveautes » (voir PUBLICATION.md).
/// - Au clic, l'appli ouvre le bon écran ([pendingRoute], lu par l'accueil).
///
/// Si Firebase n'est pas encore configuré, les rappels fonctionnent quand
/// même : seules les nouveautés envoyées à distance sont indisponibles.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  /// Sujet Firebase des nouveautés (doit correspondre à la fonction serveur).
  static const newsTopic = 'nouveautes';

  static const _remindersChannel = AndroidNotificationChannel(
    'touchly_rappels',
    'Rappels de partie',
    description: 'Championnat en cours et petits rappels pour rejouer',
  );
  static const _newsChannel = AndroidNotificationChannel(
    'touchly_nouveautes',
    'Nouveautés',
    description: 'Nouveaux thèmes et annonces Touchly',
    importance: Importance.high,
  );
  static const _brandColor = Color(0xFFFBD31F);

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _firebaseReady = false;
  int _foregroundId = 2000;

  /// Écran à ouvrir suite au clic sur une notification
  /// (`home`, `store` ou `championship:<id>`). L'accueil le consomme.
  final ValueNotifier<String?> pendingRoute = ValueNotifier<String?>(null);

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool get _supported => _isAndroid || _isIOS;

  // ─────────────────────────────────────────────
  //  Démarrage (main.dart)
  // ─────────────────────────────────────────────
  Future<void> init() async {
    if (_initialized || !_supported) return;
    _initialized = true;

    // 1. Notifications du téléphone (sans demander l'autorisation ici).
    try {
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => _openRoute(r.payload),
      );
      final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(_remindersChannel);
      await android?.createNotificationChannel(_newsChannel);

      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _openRoute(launch?.notificationResponse?.payload);
      }
    } catch (e) {
      debugPrint('Notifications locales : $e');
    }

    // 2. Firebase (nouveautés). Facultatif : l'appli fonctionne sans.
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp().timeout(const Duration(seconds: 8));
      }
      _firebaseReady = true;
      final fm = FirebaseMessaging.instance;
      // iOS : afficher aussi les nouveautés quand l'appli est ouverte.
      await fm.setForegroundNotificationPresentationOptions(alert: true, sound: true);
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _openRoute(_routeOf(m)));
      final initial = await fm.getInitialMessage();
      if (initial != null) _openRoute(_routeOf(initial));
    } catch (e) {
      _firebaseReady = false;
      debugPrint('Firebase non configuré (nouveautés désactivées) : $e');
    }

    // 3. Déconnexion : plus de rappels personnels sur ce téléphone.
    Supabase.instance.client.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.signedOut) unawaited(onSignedOut());
    });

    unawaited(refresh());
  }

  // ─────────────────────────────────────────────
  //  Autorisation
  // ─────────────────────────────────────────────
  Future<NotificationPermission> permission() async {
    if (!_supported) return NotificationPermission.denied;
    try {
      if (_firebaseReady) {
        final s = await FirebaseMessaging.instance.getNotificationSettings();
        switch (s.authorizationStatus) {
          case AuthorizationStatus.authorized:
          case AuthorizationStatus.provisional:
            return NotificationPermission.granted;
          case AuthorizationStatus.notDetermined:
            return NotificationPermission.notAsked;
          case AuthorizationStatus.denied:
          case AuthorizationStatus.deniedPermanently:
            // Android 13+ : « refusé » tant que la question n'a pas été posée.
            return _isAndroid && !await NotificationStore.osAsked()
                ? NotificationPermission.notAsked
                : NotificationPermission.denied;
        }
      }
      if (_isAndroid) {
        final on = await _local
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.areNotificationsEnabled();
        if (on == true) return NotificationPermission.granted;
        return await NotificationStore.osAsked() ? NotificationPermission.denied : NotificationPermission.notAsked;
      }
      final ios = await _local
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.checkPermissions();
      if (ios?.isEnabled ?? false) return NotificationPermission.granted;
      return await NotificationStore.osAsked() ? NotificationPermission.denied : NotificationPermission.notAsked;
    } catch (e) {
      debugPrint('Notifications — état de l\'autorisation : $e');
      return NotificationPermission.notAsked;
    }
  }

  /// Affiche la demande du système. Renvoie true si c'est accepté.
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    await NotificationStore.markOsAsked();
    try {
      if (_firebaseReady) {
        final s = await FirebaseMessaging.instance.requestPermission(alert: true, badge: false, sound: true);
        return s.authorizationStatus == AuthorizationStatus.authorized ||
            s.authorizationStatus == AuthorizationStatus.provisional;
      }
      if (_isAndroid) {
        return await _local
                .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
                ?.requestNotificationsPermission() ??
            false;
      }
      return await _local
              .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    } catch (e) {
      debugPrint('Notifications — demande d\'autorisation : $e');
      return false;
    }
  }

  /// Ouvre les réglages de notifications de Touchly dans le téléphone.
  Future<void> openSystemSettings() async {
    try {
      await _local.openAppNotificationSettings();
    } catch (e) {
      debugPrint('Notifications — réglages : $e');
    }
  }

  // ─────────────────────────────────────────────
  //  Choix du joueur
  // ─────────────────────────────────────────────
  Future<NotificationPrefs> prefs() => NotificationStore.read();

  Future<void> savePrefs(NotificationPrefs prefs) async {
    await NotificationStore.write(prefs);
    await refresh();
  }

  /// Le joueur a dit oui dans la fenêtre de l'appli : on demande au système.
  Future<bool> optIn() async {
    await NotificationStore.markAsked();
    final ok = await requestPermission();
    await NotificationStore.write(ok ? NotificationPrefs.allOn : const NotificationPrefs());
    await refresh();
    return ok;
  }

  /// « Pas maintenant » : on reproposera plus tard (3 fois au maximum).
  Future<void> declineForNow() => NotificationStore.markAsked();

  /// Faut-il proposer les notifications ? Pas au premier affichage de
  /// l'accueil, jamais si le téléphone les a bloquées, au plus 3 fois
  /// espacées de 3 semaines.
  Future<bool> shouldOffer() async {
    if (!_supported) return false;
    final visits = await NotificationStore.bumpHomeVisits();
    if (visits < 2) return false;
    if ((await prefs()).any) return false;
    final count = await NotificationStore.askCount();
    if (count >= 3) return false;
    final last = await NotificationStore.lastAsk();
    if (last != null && DateTime.now().difference(last) < const Duration(days: 21)) return false;
    return await permission() != NotificationPermission.denied;
  }

  // ─────────────────────────────────────────────
  //  Rappels + abonnement aux nouveautés
  // ─────────────────────────────────────────────

  /// Appelé par l'accueil après chaque chargement : mémorise ce que l'appli
  /// sait du joueur puis reprogramme les rappels.
  Future<void> updateContext(ReminderContext context) async {
    await NotificationStore.writeContext(context);
    await refresh();
  }

  bool _refreshing = false;

  /// Recalcule tout à partir de maintenant (ouverture, retour dans l'appli…).
  Future<void> refresh() async {
    if (!_supported || _refreshing) return;
    _refreshing = true;
    try {
      final p = await prefs();
      final granted = await permission() == NotificationPermission.granted;
      final signedIn = Supabase.instance.client.auth.currentUser != null;
      await _scheduleReminders(
        signedIn && granted ? p : const NotificationPrefs(),
        await NotificationStore.readContext(),
      );
      await _syncNewsTopic(granted && p.news);
    } catch (e) {
      debugPrint('Notifications — mise à jour : $e');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _scheduleReminders(NotificationPrefs p, ReminderContext context) async {
    for (var id = ReminderPlanner.firstId; id <= ReminderPlanner.lastId; id++) {
      await _local.cancel(id: id);
    }
    final planned = ReminderPlanner.plan(
      context: context,
      now: DateTime.now(),
      championshipEnabled: p.championship,
      comebackEnabled: p.comeback,
    );
    for (final r in planned) {
      try {
        await _local.zonedSchedule(
          id: r.id,
          // Heure locale du téléphone convertie en instant précis (UTC) :
          // gère le changement d'heure sans base de fuseaux horaires.
          scheduledDate: tz.TZDateTime.from(r.at.toUtc(), tz.UTC),
          title: r.title,
          body: r.body,
          payload: r.route,
          notificationDetails: _details(_remindersChannel, r.body),
          // Heure approximative (quelques minutes) : aucune autorisation
          // « alarmes exactes » à demander sur Android.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e) {
        debugPrint('Rappel ${r.id} : $e');
      }
    }
  }

  bool? _subscribed;

  Future<void> _syncNewsTopic(bool wanted) async {
    if (!_firebaseReady || _subscribed == wanted) return;
    try {
      final fm = FirebaseMessaging.instance;
      if (wanted) {
        // iOS : l'abonnement a besoin du jeton Apple (APNs), parfois long à arriver.
        if (_isIOS) {
          String? apns;
          for (var i = 0; i < 20 && apns == null; i++) {
            apns = await fm.getAPNSToken();
            if (apns == null) await Future<void>.delayed(const Duration(milliseconds: 500));
          }
          if (apns == null) return; // réessayé à la prochaine ouverture
        }
        await fm.subscribeToTopic(newsTopic);
      } else {
        await fm.unsubscribeFromTopic(newsTopic);
      }
      _subscribed = wanted;
    } catch (e) {
      debugPrint('Notifications — abonnement nouveautés : $e');
    }
  }

  // ─────────────────────────────────────────────
  //  Compte
  // ─────────────────────────────────────────────
  Future<void> onSignedOut() async {
    await NotificationStore.writeContext(null);
    for (var id = ReminderPlanner.firstId; id <= ReminderPlanner.lastId; id++) {
      try {
        await _local.cancel(id: id);
      } catch (_) {}
    }
  }

  /// Suppression du compte : plus aucun rappel ni nouveauté sur ce téléphone.
  Future<void> onAccountDeleted() async {
    await onSignedOut();
    await NotificationStore.reset();
    _subscribed = null;
    await _syncNewsTopic(false);
  }

  // ─────────────────────────────────────────────
  //  Outils de test (panneau visible seulement avec « flutter run »)
  // ─────────────────────────────────────────────
  static const _debugFirstId = 3000;

  /// Les rappels que le joueur recevrait s'il fermait l'appli maintenant.
  Future<List<PlannedReminder>> debugPlannedReminders() async {
    final p = await prefs();
    return ReminderPlanner.plan(
      context: await NotificationStore.readContext(),
      now: DateTime.now(),
      championshipEnabled: p.championship,
      comebackEnabled: p.comeback,
    );
  }

  /// Rappels de démonstration si le joueur n'en a aucun (pas de championnat…).
  List<PlannedReminder> _demoReminders() => ReminderPlanner.plan(
        context: const ReminderContext(
          firstName: 'Testeur',
          championship: ReminderChampionship(
            id: 'demo',
            name: 'Championnat test',
            emoji: '🏆',
            nextRound: 3,
            leaderName: 'Max',
            leaderPoints: 42,
            nextMultiplierTenths: 12,
          ),
          pointsBalance: 300,
          affordableThemeName: 'Cinéma',
          affordableThemeEmoji: '🎬',
        ),
        now: DateTime.now(),
        championshipEnabled: true,
        comebackEnabled: true,
      )
          // Championnat fictif : au clic, on reste sur l'accueil.
          .map((r) => r.route.startsWith('championship:')
              ? PlannedReminder(id: r.id, at: r.at, title: r.title, body: r.body, kind: r.kind, route: 'home')
              : r)
          .toList();

  /// Affiche tout de suite le premier rappel prévu.
  Future<bool> debugShowNow() async {
    if (await permission() != NotificationPermission.granted) return false;
    final planned = await debugPlannedReminders();
    final r = (planned.isEmpty ? _demoReminders() : planned).first;
    await _local.show(
      id: _debugFirstId,
      title: r.title,
      body: r.body,
      payload: r.route,
      notificationDetails: _details(_remindersChannel, r.body),
    );
    return true;
  }

  /// Programme tous les rappels en accéléré : un toutes les [gap].
  /// Identifiants à part : ils ne sont pas effacés quand l'appli passe en
  /// arrière-plan (on peut fermer l'appli pour tester le clic).
  Future<int> debugScheduleFast({Duration gap = const Duration(seconds: 20)}) async {
    if (await permission() != NotificationPermission.granted) return 0;
    final planned = await debugPlannedReminders();
    final list = planned.isEmpty ? _demoReminders() : planned;
    final start = DateTime.now();
    for (var i = 0; i < list.length; i++) {
      final r = list[i];
      await _local.zonedSchedule(
        id: _debugFirstId + 1 + i,
        scheduledDate: tz.TZDateTime.from(start.add(gap * (i + 1)).toUtc(), tz.UTC),
        title: r.title,
        body: r.body,
        payload: r.route,
        notificationDetails: _details(_remindersChannel, r.body),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    return list.length;
  }

  /// Nombre de notifications en attente dans le téléphone.
  Future<int> debugPendingCount() async {
    try {
      return (await _local.pendingNotificationRequests()).length;
    } catch (_) {
      return -1;
    }
  }

  bool get debugFirebaseReady => _firebaseReady;

  /// La fenêtre « Ne rate aucune partie ! » pourra réapparaître.
  Future<void> debugResetOffer() async {
    await NotificationStore.reset();
    await refresh();
  }

  // ─────────────────────────────────────────────
  //  Réception et clic
  // ─────────────────────────────────────────────
  NotificationDetails _details(AndroidNotificationChannel channel, String body) => NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: channel.importance,
          priority: channel.importance == Importance.high ? Priority.high : Priority.defaultPriority,
          icon: 'ic_notification',
          color: _brandColor,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true, presentBanner: true, presentList: true),
      );

  /// Android n'affiche pas lui-même une notification Firebase reçue appli
  /// ouverte : on l'affiche. (iOS s'en charge, voir init.)
  void _onForegroundMessage(RemoteMessage m) {
    if (!_isAndroid) return;
    final n = m.notification;
    if (n == null) return;
    final body = n.body ?? '';
    unawaited(_local.show(
      id: _foregroundId++,
      title: n.title,
      body: body,
      payload: _routeOf(m),
      notificationDetails: _details(_newsChannel, body),
    ));
  }

  String _routeOf(RemoteMessage m) {
    final r = m.data['route'];
    return r is String && r.isNotEmpty ? r : 'home';
  }

  void _openRoute(String? route) {
    if (route == null || route.isEmpty) return;
    pendingRoute.value = route;
  }
}
