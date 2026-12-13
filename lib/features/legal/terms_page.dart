import 'package:flutter/material.dart';
import 'package:touchly/core/config/app_links.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

/// Conditions d'utilisation de l'application, lisibles dans l'appli
/// (aucune page web nécessaire, aucun lien mort possible).
///
/// ⚠️ Texte à faire relire par un professionnel du droit avant publication.
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  static const updatedOn = '12 décembre 2026';

  static const _sections = <(String, String)>[
    (
      '1. Objet',
      'Les présentes conditions encadrent l\'utilisation de l\'application Touchly, '
          'compagnon du jeu de cartes d\'ambiance Touchly. L\'éditeur de l\'application est '
          'présenté dans les mentions légales. En utilisant l\'application, tu acceptes ces conditions.'
    ),
    (
      '2. Accès à l\'application',
      'Le téléchargement de l\'application et la création d\'un compte sont gratuits. '
          'Une démo est accessible sans compte. Les autres fonctionnalités demandent un compte '
          'avec une adresse e-mail valide. L\'application se joue seule ou avec les cartes du '
          'jeu physique Touchly.'
    ),
    (
      '3. Ton compte',
      'Tu t\'engages à donner des informations exactes et à garder ton mot de passe secret. '
          'Un compte est personnel. Tu peux supprimer ton compte à tout moment depuis '
          'l\'application : Règles & paramètres → Supprimer mon compte. La suppression efface '
          'définitivement ton profil, tes points, tes thèmes débloqués et tes championnats.'
    ),
    (
      '4. Points Touchly et achats intégrés',
      'Les points Touchly se gagnent en jouant ou s\'achètent dans l\'application (achat '
          'intégré). Ils servent à débloquer des thèmes et des questions supplémentaires. '
          'Les points n\'ont aucune valeur monétaire, ne sont ni échangeables ni transférables, '
          'et ne sont pas remboursables, sauf lorsque la loi ou les règles de la boutique '
          'd\'applications le prévoient.\n\n'
          'Les paiements sont traités par l\'App Store d\'Apple ou Google Play, selon leurs '
          'propres conditions. Les points achetés sont crédités immédiatement : en validant '
          'l\'achat, tu demandes cette exécution immédiate et tu reconnais perdre ton droit de '
          'rétractation (article L221-28 du Code de la consommation).'
    ),
    (
      '5. Thème Spicy (18+)',
      'Le thème Spicy contient des questions sur la sexualité, sous forme de texte. '
          'Il est réservé aux personnes majeures, qui confirment leur âge avant d\'y accéder.'
    ),
    (
      '6. Mode Apéro',
      'Le mode Apéro se joue avec la boisson de ton choix, avec ou sans alcool. Boire de '
          'l\'alcool n\'est jamais obligatoire. La consommation d\'alcool est interdite aux '
          'mineurs. L\'abus d\'alcool est dangereux pour la santé : consomme avec modération, '
          'et ne prends jamais le volant après avoir bu.'
    ),
    (
      '7. Jouer en sécurité',
      'Touchly se joue en attrapant des cartes plus vite que les autres. Joue dans un espace '
          'dégagé, sans geste brusque, et fais attention aux autres joueurs.'
    ),
    (
      '8. Contenus que tu ajoutes',
      'Les noms de championnats et de joueurs ainsi que les photos d\'équipe doivent rester '
          'respectueux et légaux. Pour une photo, tu dois avoir l\'accord des personnes qui y '
          'apparaissent. L\'éditeur peut supprimer un contenu qui ne respecte pas ces règles.'
    ),
    (
      '9. Propriété intellectuelle',
      'L\'application, ses questions, ses textes, ses images, ses sons et la marque Touchly '
          'sont protégés. Ils sont mis à ta disposition pour un usage personnel et non '
          'commercial. Toute copie ou réutilisation sans autorisation est interdite.'
    ),
    (
      '10. Données personnelles',
      'Les données collectées et tes droits sont décrits dans la politique de '
          'confidentialité.'
    ),
    (
      '11. Disponibilité et évolution',
      'L\'éditeur fait son possible pour que l\'application fonctionne en continu, sans '
          'pouvoir le garantir (maintenance, panne, connexion internet). L\'application peut '
          'évoluer : thèmes, fonctionnalités et règles du jeu peuvent changer.'
    ),
    (
      '12. Modification des conditions',
      'Ces conditions peuvent être mises à jour. La date de dernière mise à jour figure en '
          'haut de cette page. Continuer à utiliser l\'application après une modification vaut '
          'acceptation des nouvelles conditions.'
    ),
    (
      '13. Droit applicable et litiges',
      'Ces conditions sont soumises au droit français. En cas de litige, contacte d\'abord '
          'l\'équipe Touchly pour trouver une solution amiable. Tu peux aussi recourir '
          'gratuitement au médiateur de la consommation indiqué dans nos conditions générales '
          'de vente (touchly.shop/cgv).'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TouchlyBackground(
        child: SafeArea(
          child: ResponsiveWidth(
            maxWidth: TouchlyBreakpoints.reading,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TouchlyBackButton(onTap: () => Navigator.pop(context)),
                ),
                const SizedBox(height: 18),
                const StrokeText(
                  'Conditions\nd\'utilisation',
                  textAlign: TextAlign.left,
                  strokeColor: TouchlyColors.ink,
                  strokeWidth: 7,
                  style: TextStyle(
                    fontFamily: TouchlyFonts.card,
                    fontWeight: FontWeight.w800,
                    color: TouchlyColors.brandYellow,
                    fontSize: 32,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Dernière mise à jour : $updatedOn',
                    style: TextStyle(color: TouchlyColors.textSub, fontSize: 13)),
                const SizedBox(height: 18),
                for (final (title, body) in _sections) ...[
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    decoration: touchlySticker(color: Colors.white, radius: 18, depth: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title,
                          style: const TextStyle(
                            fontFamily: TouchlyFonts.card,
                            color: TouchlyColors.ink,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          )),
                      const SizedBox(height: 6),
                      Text(body,
                          style: TextStyle(
                            color: TouchlyColors.ink.withOpacity(0.85),
                            fontSize: 14.5,
                            height: 1.45,
                          )),
                    ]),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 6),
                Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                  _LinkChip(label: 'Confidentialité', url: AppLinks.privacyPolicy),
                  _LinkChip(label: 'Mentions légales', url: AppLinks.legalNotice),
                  _LinkChip(label: 'Nous contacter', url: AppLinks.contact),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkChip extends StatelessWidget {
  final String label;
  final String url;
  const _LinkChip({required this.label, required this.url});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => AppLinks.open(context, url),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: touchlySticker(color: TouchlyColors.yellow, radius: 16, borderWidth: 2, depth: 2.5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(color: TouchlyColors.ink, fontWeight: FontWeight.w800, fontSize: 13.5)),
          const SizedBox(width: 4),
          const Icon(Icons.north_east_rounded, size: 15, color: TouchlyColors.ink),
        ]),
      ),
    );
  }
}
