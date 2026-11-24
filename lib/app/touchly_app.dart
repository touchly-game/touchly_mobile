import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/features/auth/pages/reset_password_page.dart';
import 'package:touchly/features/home/pages/home_page.dart';
import 'package:touchly/features/onboarding/pages/onboarding_page.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class TouchlyApp extends StatefulWidget {
  const TouchlyApp({super.key});

  @override
  State<TouchlyApp> createState() => _TouchlyAppState();
}

class _TouchlyAppState extends State<TouchlyApp> {
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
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
      home: signedIn ? const GameHomePage() : const OnboardingPage(),
    );
  }
}
