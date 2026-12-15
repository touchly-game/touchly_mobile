import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/config/app_links.dart';
import 'package:touchly/core/notifications/notification_widgets.dart';
import 'package:touchly/features/account/account_sheet.dart';
import 'package:touchly/features/auth/pages/login_page.dart';
import 'package:touchly/features/legal/terms_page.dart';
import 'package:touchly/features/onboarding/pages/onboarding_page.dart';
import 'package:touchly/features/review/review_request_dialog.dart';
import 'package:touchly/features/support/problem_report_sheet.dart';

// ─────────────────────────────────────────────
//  Règles & paramètres — style cartes du jeu physique :
//  étiquettes blanches, pastilles aux couleurs des cartes A / B / C.
// ─────────────────────────────────────────────
const _ink = TouchlyColors.ink;

class RulesSettingsPage extends StatefulWidget {
  const RulesSettingsPage({super.key});

  @override
  State<RulesSettingsPage> createState() => _RulesSettingsPageState();
}

class _RulesSettingsPageState extends State<RulesSettingsPage> {
  // ── Ouvre un lien externe (adresses dans core/config/app_links.dart) ──
  Future<void> _openLink(String url, {String label = 'Lien'}) => AppLinks.open(context, url);

  String? get _email => Supabase.instance.client.auth.currentUser?.email;
  bool get _signedIn => Supabase.instance.client.auth.currentUser != null;

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Tu pourras te reconnecter à tout moment avec ton e-mail et ton mot de passe.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: TouchlyColors.textSub)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Se déconnecter',
                style: TextStyle(color: TouchlyColors.brandYellow, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const OnboardingPage()),
      (_) => false,
    );
  }

  /// Hors connexion : explique comment supprimer un compte.
  void _deletionHelp() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer un compte'),
        content: const Text(
          'Connecte-toi à ton compte, puis ouvre Règles & paramètres → « Supprimer mon compte ». '
          'La suppression est immédiate et définitive.\n\n'
          'Tu n\'arrives plus à te connecter ? Fais ta demande via la page contact : '
          'nous supprimons ton compte et tes données.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _openLink(AppLinks.contact);
            },
            child: const Text('Page contact', style: TextStyle(color: TouchlyColors.textSub)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage()));
            },
            child: const Text('Se connecter',
                style: TextStyle(color: TouchlyColors.brandYellow, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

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
                _Header(onBack: () => Navigator.pop(context)),
                const SizedBox(height: 24),

                // ── Le jeu ──
                _SectionCard(children: [
                  _LinkTile(
                    icon: Icons.sports_esports_rounded,
                    accent: TouchlyColors.cardBlue,
                    label: 'Comment jouer',
                    onTap: () => _openLink(AppLinks.howToPlay),
                  ),
                  const _RowDivider(),
                  _LinkTile(
                    icon: Icons.help_outline_rounded,
                    accent: TouchlyColors.cardGreen,
                    label: 'Foire aux questions',
                    onTap: () => _openLink(AppLinks.faq),
                  ),
                  const _RowDivider(),
                  _LinkTile(
                    icon: Icons.campaign_rounded,
                    accent: TouchlyColors.brandYellow,
                    label: 'Actualités & mises à jour',
                    onTap: () => _openLink(AppLinks.news),
                  ),
                  const _RowDivider(),
                  _LinkTile(
                    icon: Icons.storefront_rounded,
                    accent: TouchlyColors.cardRed,
                    label: 'La boutique en ligne',
                    onTap: () => _openLink(AppLinks.shop),
                  ),
                ]),

                const SizedBox(height: 28),
                const SectionHeader(title: 'Suivez-nous'),
                const SizedBox(height: 14),
                _SocialRow(onTap: _openLink),

                const SizedBox(height: 28),
                const SectionHeader(title: 'Touchly'),
                const SizedBox(height: 14),
                _SectionCard(children: [
                  _LinkTile(
                    icon: Icons.star_rounded,
                    accent: TouchlyColors.brandYellow,
                    label: "Noter l'application",
                    trailingIcon: Icons.chevron_right_rounded,
                    onTap: ReviewRequestService.openStorePage,
                  ),
                  const _RowDivider(),
                  // Builder : sur iPad, la feuille de partage s'ouvre depuis cette ligne.
                  Builder(
                    builder: (tileContext) => _LinkTile(
                      icon: Icons.ios_share_rounded,
                      accent: TouchlyColors.cardBlue,
                      label: "Partager l'application",
                      trailingIcon: Icons.chevron_right_rounded,
                      onTap: () => AppLinks.shareApp(tileContext),
                    ),
                  ),
                  const _RowDivider(),
                  _LinkTile(
                    icon: Icons.rate_review_outlined,
                    accent: TouchlyColors.brandYellow,
                    label: "Donner mon avis à l'équipe",
                    trailingIcon: Icons.chevron_right_rounded,
                    onTap: () => ReviewRequestService.showFeedback(context),
                  ),
                  const _RowDivider(),
                  _LinkTile(
                    icon: Icons.mail_outline_rounded,
                    accent: TouchlyColors.cardGreen,
                    label: 'Nous contacter',
                    onTap: () => _openLink(AppLinks.contact),
                  ),
                  const _RowDivider(),
                  _LinkTile(
                    icon: Icons.flag_outlined,
                    accent: TouchlyColors.cardRed,
                    label: 'Signaler un problème',
                    trailingIcon: Icons.chevron_right_rounded,
                    onTap: () => showProblemReportSheet(context),
                  ),
                ]),

                // ── Notifications (accord explicite exigé par Apple, règle 4.5.4) ──
                const SizedBox(height: 28),
                const SectionHeader(title: 'Notifications'),
                const SizedBox(height: 14),
                const NotificationSettingsCard(),
                // Visible uniquement avec « flutter run » : jamais dans la version publiée.
                if (kDebugMode) ...[
                  const SizedBox(height: 14),
                  const NotificationDebugPanel(),
                ],

                // ── Compte (suppression exigée par l'App Store et Google Play) ──
                const SizedBox(height: 28),
                const SectionHeader(title: 'Mon compte'),
                const SizedBox(height: 14),
                _SectionCard(children: [
                  if (_signedIn) ...[
                    _LinkTile(
                      icon: Icons.person_outline_rounded,
                      accent: TouchlyColors.cardBlue,
                      label: _email ?? 'Compte connecté',
                      trailingIcon: Icons.verified_user_outlined,
                      onTap: () {},
                    ),
                    const _RowDivider(),
                    _LinkTile(
                      icon: Icons.logout_rounded,
                      accent: TouchlyColors.brandYellow,
                      label: 'Se déconnecter',
                      trailingIcon: Icons.chevron_right_rounded,
                      onTap: _logout,
                    ),
                    const _RowDivider(),
                    _LinkTile(
                      icon: Icons.delete_forever_rounded,
                      accent: TouchlyColors.cardRed,
                      label: 'Supprimer mon compte',
                      danger: true,
                      trailingIcon: Icons.chevron_right_rounded,
                      onTap: () => confirmAccountDeletion(context),
                    ),
                  ] else
                    _LinkTile(
                      icon: Icons.delete_outline_rounded,
                      accent: TouchlyColors.cardRed,
                      label: 'Supprimer un compte',
                      trailingIcon: Icons.chevron_right_rounded,
                      onTap: _deletionHelp,
                    ),
                ]),

                // ── Informations légales ──
                const SizedBox(height: 28),
                const SectionHeader(title: 'Informations légales'),
                const SizedBox(height: 14),
                _SectionCard(children: [
                  _LinkTile(
                    icon: Icons.description_outlined,
                    accent: TouchlyColors.cardBlue,
                    label: "Conditions d'utilisation",
                    trailingIcon: Icons.chevron_right_rounded,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsPage())),
                  ),
                  const _RowDivider(),
                  _LinkTile(
                    icon: Icons.privacy_tip_outlined,
                    accent: TouchlyColors.cardGreen,
                    label: 'Politique de confidentialité',
                    onTap: () => _openLink(AppLinks.privacyPolicy),
                  ),
                  const _RowDivider(),
                  _LinkTile(
                    icon: Icons.gavel_rounded,
                    accent: TouchlyColors.brandYellow,
                    label: 'Mentions légales',
                    onTap: () => _openLink(AppLinks.legalNotice),
                  ),
                ]),

                const SizedBox(height: 30),
                Center(
                  child: Column(children: [
                    Image.asset('lib/assets/images/logo_touchly.png', height: 46),
                    const SizedBox(height: 6),
                    Text(
                      'Touchly · v1.0.0',
                      style: TextStyle(
                        color: TouchlyColors.textSub.withOpacity(0.7),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                      ),
                    ),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  En-tête : retour + grand titre façon carte
// ─────────────────────────────────────────────
class _Header extends StatelessWidget {
  final VoidCallback onBack;
  const _Header({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TouchlyBackButton(onTap: onBack),
        const SizedBox(height: 20),
        const StrokeText(
          'Règles &\nparamètres',
          textAlign: TextAlign.left,
          strokeColor: _ink,
          strokeWidth: 7,
          style: TextStyle(
            fontFamily: TouchlyFonts.card,
            fontWeight: FontWeight.w800,
            color: TouchlyColors.brandYellow,
            fontSize: 34,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        const StickerBadge(label: 'ATTRAPE. ESQUIVE. GAGNE !', fontSize: 11.5, angle: -0.03),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Carte de section : boîte transparente (on voit le bleu du fond)
// ─────────────────────────────────────────────
class _SectionCard extends StatelessWidget {
  final List<Widget> children;
  const _SectionCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: touchlyGlass(radius: 22),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(children: children),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      color: Colors.white.withOpacity(0.14),
      thickness: 1.5,
      height: 2,
      indent: 70,
      endIndent: 16,
    );
  }
}

// ─────────────────────────────────────────────
//  Ligne cliquable (pastille + label + trailing)
// ─────────────────────────────────────────────
class _LinkTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final IconData trailingIcon;
  final VoidCallback onTap;
  final bool danger;

  const _LinkTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.onTap,
    this.trailingIcon = Icons.north_east_rounded,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        splashColor: accent.withOpacity(0.15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40, height: 40,
                decoration: touchlySticker(color: accent, radius: 12, borderWidth: 2, depth: 2.5),
                child: Icon(icon, color: TouchlyColors.onColor(accent), size: 21),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: danger ? TouchlyColors.error : TouchlyColors.white,
                    fontSize: 15.5,
                    fontWeight: danger ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              Icon(trailingIcon, color: TouchlyColors.textSub.withOpacity(0.8), size: 19),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Réseaux sociaux : deux cartes aux couleurs du jeu
// ─────────────────────────────────────────────
class _SocialRow extends StatelessWidget {
  final Future<void> Function(String url, {String label}) onTap;
  const _SocialRow({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SocialButton(
            icon: Icons.camera_alt_outlined,
            label: 'Instagram',
            color: TouchlyColors.cardRed,
            angle: -0.03,
            onTap: () => onTap(AppLinks.instagram, label: 'Instagram'),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _SocialButton(
            icon: Icons.facebook_rounded,
            label: 'Facebook',
            color: TouchlyColors.cardBlue,
            angle: 0.03,
            onTap: () => onTap(AppLinks.facebook, label: 'Facebook'),
          ),
        ),
      ],
    );
  }
}

class _SocialButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final double angle;
  final VoidCallback onTap;
  const _SocialButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.angle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.94,
      child: Transform.rotate(
        angle: angle,
        child: Container(
          height: 88,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: _ink, offset: Offset(0, 4))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: CustomPaint(
              painter: RaysPainter(
                base: color,
                light: Color.lerp(color, Colors.white, 0.25)!,
                dark: Color.lerp(color, _ink, 0.12)!,
                rays: 22,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 27, shadows: const [Shadow(color: _ink, offset: Offset(0, 2))]),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      fontFamily: TouchlyFonts.display,
                      color: Colors.white,
                      fontSize: 13.5,
                      shadows: [Shadow(color: _ink, offset: Offset(0, 1.5))],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
