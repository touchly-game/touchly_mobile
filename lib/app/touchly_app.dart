import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/notifications/notification_service.dart';
import 'package:touchly/core/theme/touchly_theme.dart';
import 'package:touchly/features/auth/pages/reset_password_page.dart';
import 'package:touchly/features/home/pages/home_page.dart';
import 'package:touchly/features/onboarding/pages/onboarding_page.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class TouchlyApp extends StatefulWidget {
  const TouchlyApp({super.key});

  @override
  State<TouchlyApp> createState() => _TouchlyAppState();
}

class _TouchlyAppState extends State<TouchlyApp> with WidgetsBindingObserver {
  StreamSubscription<AuthState>? _authSub;

  // Retour dans l'appli ou mise en arrière-plan : les rappels repartent de
  // maintenant (un joueur actif ne reçoit jamais de rappel « reviens jouer »).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || state == AppLifecycleState.paused) {
      NotificationService.instance.refresh();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        navigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const ResetPasswordPage()),
          (_) => false,
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Session déjà ouverte → directement l'accueil (plus besoin de se
    // reconnecter à chaque lancement).
    final signedIn = Supabase.instance.client.auth.currentSession != null;
    return MaterialApp(
      title: 'Touchly',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: TouchlyTheme.data,
      builder: (context, child) => _OrientationPolicy(child: child ?? const SizedBox.shrink()),
      home: signedIn ? const GameHomePage() : const OnboardingPage(),
    );
  }
}

/// Orientation : portrait sur téléphone, libre sur tablette.
///
/// Sur un grand écran (petit côté ≥ 600), Android 16 et iPadOS imposent de
/// toute façon la rotation et le redimensionnement : l'appli s'y adapte.
/// Réévalué à chaque changement de taille (pliables, fenêtres iPad).
class _OrientationPolicy extends StatefulWidget {
  final Widget child;
  const _OrientationPolicy({required this.child});

  @override
  State<_OrientationPolicy> createState() => _OrientationPolicyState();
}

class _OrientationPolicyState extends State<_OrientationPolicy> {
  bool? _phone;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // On regarde l'écran de l'appareil (pas la fenêtre) : une fenêtre iPad
    // rétrécie ou un écran partagé ne doivent pas verrouiller le portrait.
    final display = View.of(context).display;
    var size = display.size / display.devicePixelRatio;
    if (size.isEmpty) size = MediaQuery.sizeOf(context);
    if (size.isEmpty) return;
    final phone = size.shortestSide < 600;
    if (phone == _phone) return;
    _phone = phone;
    SystemChrome.setPreferredOrientations(
      phone ? const [DeviceOrientation.portraitUp] : DeviceOrientation.values,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
