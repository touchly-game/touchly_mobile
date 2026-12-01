import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/app/touchly_app.dart';
import 'package:touchly/core/analytics/usage_tracker.dart';
import 'package:touchly/core/config/supabase_config.dart';
import 'package:touchly/features/economy/data/points_purchase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  // Écoute les achats de points dès le démarrage (un achat interrompu
  // est redélivré par le store au lancement suivant).
  PointsPurchaseService.instance.init();

  // Temps d'utilisation (statistiques globales, consultables dans Supabase).
  UsageTracker.instance.start();

  runApp(const TouchlyApp());
}
