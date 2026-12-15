import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/app/touchly_app.dart';
import 'package:touchly/core/analytics/usage_tracker.dart';
import 'package:touchly/core/config/supabase_config.dart';
import 'package:touchly/core/notifications/notification_service.dart';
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

  // Notifications (rappels + nouveautés Firebase). Ne bloque jamais le
  // démarrage plus de 4 secondes : la suite se termine en arrière-plan.
  await NotificationService.instance.init().timeout(const Duration(seconds: 4), onTimeout: () {});

  // Licences des polices Touchly (affichée dans « Licences » de l'appli).
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('lib/assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Fredoka', 'Montserrat'], text);
    final apache = await rootBundle.loadString('lib/assets/fonts/LuckiestGuy-LICENSE.txt');
    yield LicenseEntryWithLineBreaks(const ['Luckiest Guy'], apache);
  });

  runApp(const TouchlyApp());
}
