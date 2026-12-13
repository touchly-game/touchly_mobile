import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/notifications/notification_service.dart';

/// Suppression définitive du compte, depuis l'appli.
/// Exigée par l'App Store (règle 5.1.1(v)) et par Google Play.
///
/// 1. supprime les photos d'équipe du joueur (Supabase Storage) ;
/// 2. appelle `delete_my_account()` : toutes ses données puis son compte,
///    en une seule transaction côté serveur ;
/// 3. ferme la session sur le téléphone et efface les préférences liées.
class AccountService {
  AccountService._();

  static const _photoBucket = 'championship-photos';

  static Future<void> deleteMyAccount() async {
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser?.id;
    if (uid == null) throw const AuthException('not_authenticated');

    // 1. Photos : Supabase refuse leur suppression en SQL, on passe par l'API.
    final paths = <String>{};
    try {
      final rows = await db.rpc('touchly_my_photo_paths');
      if (rows is List) {
        for (final r in rows) {
          if (r is String) {
            paths.add(r);
          } else if (r is Map && r.isNotEmpty) {
            paths.add(r.values.first.toString());
          }
        }
      }
    } catch (e) {
      debugPrint('Suppression compte — chemins photos : $e');
    }
    try {
      final storage = db.storage.from(_photoBucket);
      for (final item in await storage.list(path: uid)) {
        if (item.id == null) {
          // Dossier d'un championnat
          for (final f in await storage.list(path: '$uid/${item.name}')) {
            if (f.id != null) paths.add('$uid/${item.name}/${f.name}');
          }
        } else {
          paths.add('$uid/${item.name}');
        }
      }
    } catch (e) {
      debugPrint('Suppression compte — liste des photos : $e');
    }
    if (paths.isNotEmpty) {
      try {
        await db.storage.from(_photoBucket).remove(paths.toList());
      } catch (e) {
        debugPrint('Suppression compte — photos : $e');
      }
    }

    // 2. Données + compte (lève une erreur si le serveur refuse).
    await db.rpc('delete_my_account');

    // Plus aucun rappel ni nouveauté sur ce téléphone.
    try {
      await NotificationService.instance.onAccountDeleted();
    } catch (e) {
      debugPrint('Suppression compte — notifications : $e');
    }

    // 3. Côté téléphone
    try {
      await db.auth.signOut();
    } catch (_) {
      // Le compte n'existe plus : la session locale est effacée quand même.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys().where((k) => k.contains(uid)).toList()) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }
}
