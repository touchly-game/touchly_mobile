import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

/// Déclaration de majorité pour les thèmes réservés aux adultes (Spicy).
///
/// - Demandée une seule fois, avant le premier accès (achat ou partie).
/// - Enregistrée sur le compte (Supabase : `app_users.adult_confirmed_at`),
///   donc conservée après une déconnexion ou sur un autre téléphone.
/// - Le serveur refuse les questions d'un thème 18+ tant qu'elle n'est pas
///   faite : impossible de la contourner depuis l'appli.
/// - Ce n'est PAS une vérification d'identité ou d'âge légal.
class AdultContentGate {
  AdultContentGate._();

  static const _prefsPrefix = 'touchly.adult_confirmed.';
  static final Set<String> _confirmedUsers = {};

  /// true si l'utilisateur a déjà confirmé, ou confirme maintenant.
  static Future<bool> ensure(BuildContext context, {AppTheme? theme}) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      showTouchlySnack(context, 'Connecte-toi pour accéder à ce thème.', error: true);
      return false;
    }
    if (_confirmedUsers.contains(uid)) return true;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('$_prefsPrefix$uid') == true) {
      _confirmedUsers.add(uid);
      return true;
    }

    try {
      if (await EconomyRepository.instance.fetchAdultConfirmation()) {
        await _remember(prefs, uid);
        return true;
      }
    } catch (e) {
      debugPrint('Confirmation 18+ (lecture) : $e');
    }

    if (!context.mounted) return false;
    final accepted = await _showWarning(context, theme);
    if (accepted != true || !context.mounted) return false;

    try {
      await EconomyRepository.instance.confirmAdultContent();
    } catch (e) {
      debugPrint('Confirmation 18+ (enregistrement) : $e');
      if (context.mounted) {
        showTouchlySnack(context, 'Connexion impossible. Réessaie dans un instant.', error: true);
      }
      return false;
    }
    await _remember(prefs, uid);
    return true;
  }

  static Future<void> _remember(SharedPreferences prefs, String uid) async {
    _confirmedUsers.add(uid);
    await prefs.setBool('$_prefsPrefix$uid', true);
  }

  static Future<bool?> _showWarning(BuildContext context, AppTheme? theme) {
    HapticFeedback.mediumImpact();
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF4A1210), TouchlyColors.surface],
            ),
            border: Border.all(color: Colors.white.withOpacity(0.85), width: 3),
            boxShadow: const [BoxShadow(color: TouchlyColors.brandRedDeep, offset: Offset(0, 6))],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('🌶️', style: TextStyle(fontSize: 46)),
            const SizedBox(height: 8),
            const AdultBadge(large: true),
            const SizedBox(height: 14),
            const Text('ATTENTION, LE MODE SPICY ARRIVE !',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 19, fontWeight: FontWeight.w900, height: 1.2, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
            const SizedBox(height: 10),
            const Text(
              'Ce thème contient des questions et des situations destinées à un public adulte. '
              'En continuant, tu confirmes avoir au moins 18 ans.',
              textAlign: TextAlign.center,
              style: TextStyle(color: TouchlyColors.white, fontSize: 14, height: 1.45),
            ),
            const SizedBox(height: 8),
            Text(
              'Il s\'agit d\'une déclaration sur l\'honneur, enregistrée sur ton compte '
              '(ce n\'est pas une vérification d\'identité).',
              textAlign: TextAlign.center,
              style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.85), fontSize: 11.5, height: 1.4),
            ),
            const SizedBox(height: 18),
            StickerButton(
              label: 'J\'ai 18 ans ou plus – Continuer',
              color: SpicyStyle.accent,
              textColor: Colors.white,
              height: 52,
              onTap: () => Navigator.pop(ctx, true),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Retour', style: TextStyle(color: Colors.white70)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Identité visuelle des thèmes 18+.
class SpicyStyle {
  SpicyStyle._();
  static const Color accent = Color(0xFFE94B37);
  static const LinearGradient gradient = LinearGradient(colors: [Color(0xFFE94B37), Color(0xFFB11918)]);
}

/// Badge « 18+ ».
class AdultBadge extends StatelessWidget {
  final bool large;
  const AdultBadge({super.key, this.large = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: large ? 10 : 6, vertical: large ? 4 : 2),
        decoration: touchlySticker(
          gradient: SpicyStyle.gradient,
          radius: 8,
          borderWidth: large ? 2 : 1.5,
          depth: large ? 2.5 : 1.5,
        ),
        child: Text(large ? 'RÉSERVÉ AUX ADULTES – 18+' : '18+',
            style: TextStyle(
                fontFamily: TouchlyFonts.display,
                color: TouchlyColors.white,
                fontSize: large ? 12 : 10,
                letterSpacing: 0.5)),
      );
}
