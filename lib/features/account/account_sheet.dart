import 'package:flutter/material.dart';
import 'package:touchly/core/config/app_links.dart';
import 'package:touchly/core/services/account_service.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/onboarding/pages/onboarding_page.dart';
import 'package:touchly/features/settings/pages/rules_settings_page.dart';

/// Feuille « Mon compte » (depuis l'avatar de l'accueil) : réglages, liens
/// légaux, contact, déconnexion et suppression du compte.
Future<void> showAccountSheet(
  BuildContext context, {
  required String displayName,
  required String? email,
  required String initials,
  required VoidCallback onLogout,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      void close(VoidCallback then) {
        Navigator.pop(sheetContext);
        then();
      }

      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: touchlyGlass(shape: BoxShape.circle, opacity: 0.14, borderWidth: 2.2, border: Colors.white.withOpacity(0.7)),
                child: Center(
                  child: initials.isNotEmpty
                      ? Text(initials,
                          style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.white, fontSize: 19))
                      : const Icon(Icons.person_rounded, color: TouchlyColors.white, size: 26),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(displayName.isNotEmpty ? displayName : 'Mon compte',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: TouchlyFonts.card,
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
                      )),
                  if (email != null && email.isNotEmpty)
                    Text(email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            _AccountTile(
              icon: Icons.tune_rounded,
              label: 'Règles & paramètres',
              onTap: () => close(() => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RulesSettingsPage()),
                  )),
            ),
            _AccountTile(
              icon: Icons.privacy_tip_outlined,
              label: 'Politique de confidentialité',
              onTap: () => close(() => AppLinks.open(context, AppLinks.privacyPolicy)),
            ),
            _AccountTile(
              icon: Icons.mail_outline_rounded,
              label: 'Nous contacter',
              onTap: () => close(() => AppLinks.open(context, AppLinks.contact)),
            ),
            _AccountTile(
              icon: Icons.logout_rounded,
              label: 'Se déconnecter',
              onTap: () => close(onLogout),
            ),
            const SizedBox(height: 6),
            _AccountTile(
              icon: Icons.delete_forever_rounded,
              label: 'Supprimer mon compte',
              danger: true,
              onTap: () => close(() => confirmAccountDeletion(context)),
            ),
          ]),
        ),
      );
    },
  );
}

/// Confirmation puis suppression définitive du compte.
Future<void> confirmAccountDeletion(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Supprimer ton compte ?'),
      content: const Text(
        'C\'est définitif. Seront effacés : ton profil, tes points, tes thèmes '
        'débloqués, tes championnats et leurs photos.\n\n'
        'Les points achetés ne sont pas remboursables. Tu pourras recréer un '
        'compte plus tard, mais tout repartira de zéro.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Annuler', style: TextStyle(color: TouchlyColors.textSub)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Supprimer définitivement',
              style: TextStyle(color: Color(0xFFFF7A66), fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;

  // Fenêtre d'attente non fermable pendant la suppression
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator(color: TouchlyColors.yellow, strokeWidth: 3)),
    ),
  );
  try {
    await AccountService.deleteMyAccount();
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop(); // fenêtre d'attente
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const OnboardingPage()),
      (_) => false,
    );
    showTouchlySnack(context, 'Ton compte et tes données ont été supprimés.');
  } catch (e) {
    debugPrint('Suppression du compte : $e');
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    showTouchlySnack(
      context,
      'La suppression n\'a pas abouti. Vérifie ta connexion et réessaie, ou écris à ${AppLinks.contactEmail}.',
      error: true,
    );
  }
}

class _AccountTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  const _AccountTile({required this.icon, required this.label, required this.onTap, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFFF7A66) : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: TouchlyColors.ink.withOpacity(danger ? 0.25 : 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: danger ? color.withOpacity(0.6) : Colors.white24, width: 1.5),
          ),
          child: Row(children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: TextStyle(color: color, fontSize: 15.5, fontWeight: FontWeight.w700)),
            ),
            Icon(Icons.chevron_right_rounded, color: color.withOpacity(0.7)),
          ]),
        ),
      ),
    );
  }
}
