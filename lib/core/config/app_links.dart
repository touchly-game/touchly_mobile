import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

/// Liens et adresses de l'appli, au même endroit.
///
/// ⚠️ Avant l'envoi aux stores : ces pages doivent exister et s'ouvrir.
/// L'App Store refuse une appli avec un lien mort, et exige une politique de
/// confidentialité accessible depuis l'appli.
class AppLinks {
  AppLinks._();

  // ── Site touchly.shop ──
  static const website = 'https://touchly.shop';
  static const shop = 'https://touchly.shop/';
  static const howToPlay = 'https://touchly.shop/modes-de-jeu';
  static const faq = 'https://touchly.shop/faq';
  static const news = 'https://touchly.shop/actualites';
  static const contact = 'https://touchly.shop/contact';

  // ── Informations légales ──
  /// Politique de confidentialité (obligatoire App Store + Google Play).
  static const privacyPolicy = 'https://touchly.shop/confidentialite';
  static const legalNotice = 'https://touchly.shop/mentions-legales';

  /// Page web de demande de suppression de compte, à indiquer dans le
  /// formulaire « Sécurité des données » de Google Play (pas dans l'appli).
  static const accountDeletion = 'https://touchly.shop/suppression-compte';

  /// Page affichée après le clic sur le lien de confirmation de l'e-mail
  /// (à ajouter dans Supabase → Authentication → URL Configuration →
  /// Redirect URLs).
  static const emailConfirmed = 'https://touchly.shop/compte-confirme';

  /// « Offrir Touchly » (écran d'accueil) : le jeu physique sur le site.
  static const physicalGame = website;

  // ── Réseaux sociaux ──
  static const instagram = 'https://www.instagram.com/touchly.game/';
  static const facebook = 'https://www.facebook.com/people/Touchly/61577421013370/';

  static const contactEmail = 'contact@touchly.shop';

  /// Identifiant Apple de l'appli : App Store Connect → ton appli →
  /// Informations sur l'app → « Identifiant Apple » (une suite de chiffres).
  /// Tant qu'il est vide, « Noter l'application » ouvre la fenêtre de note
  /// du système sur iPhone / iPad.
  static const appStoreId = '6849283418';

  /// Texte envoyé par « Partager l'application ».
  static const shareText =
      'Découvre Touchly 🎉 le jeu d\'ambiance où il faut attraper la bonne carte avant les autres ! '
      'Attrape. Esquive. Gagne ! $website';

  static Future<void> open(BuildContext context, String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && context.mounted) {
      showTouchlySnack(context, 'Impossible d\'ouvrir le lien. Réessaie plus tard.', error: true);
    }
  }

  /// Feuille de partage du système. [context] doit être celui du bouton :
  /// sur iPad, la feuille s'ouvre en bulle à partir de sa position.
  static Future<void> shareApp(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
    try {
      await SharePlus.instance.share(ShareParams(
        text: shareText,
        subject: 'Touchly, le jeu d\'ambiance',
        sharePositionOrigin: origin,
      ));
    } catch (e) {
      debugPrint('Partage : $e');
      if (context.mounted) showTouchlySnack(context, 'Partage impossible pour le moment.', error: true);
    }
  }
}
