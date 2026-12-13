import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/config/app_links.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

/// E-mails de confirmation d'adresse.
class AuthEmails {
  AuthEmails._();

  /// Renvoie l'e-mail de confirmation d'inscription.
  static Future<void> resendConfirmation(String email) {
    return Supabase.instance.client.auth.resend(
      type: OtpType.signup,
      email: email,
      emailRedirectTo: AppLinks.emailConfirmed,
    );
  }

  /// Message lisible pour une erreur d'envoi.
  static String errorMessage(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('rate limit') || m.contains('seconds') || m.contains('429')) {
      return 'Patiente une minute avant de redemander un e-mail.';
    }
    return 'Envoi impossible pour le moment. Réessaie dans un instant.';
  }
}

/// Bouton « Renvoyer l'e-mail » avec un délai d'une minute entre deux envois.
class ResendEmailButton extends StatefulWidget {
  final String email;
  const ResendEmailButton({super.key, required this.email});

  @override
  State<ResendEmailButton> createState() => _ResendEmailButtonState();
}

class _ResendEmailButtonState extends State<ResendEmailButton> {
  static const _cooldown = 60;
  int _left = 0;
  bool _sending = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    setState(() => _sending = true);
    try {
      await AuthEmails.resendConfirmation(widget.email);
      if (!mounted) return;
      showTouchlySnack(context, 'E-mail renvoyé à ${widget.email} 📩');
      setState(() => _left = _cooldown);
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return t.cancel();
        setState(() => _left--);
        if (_left <= 0) t.cancel();
      });
    } catch (e) {
      if (mounted) showTouchlySnack(context, AuthEmails.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = _sending || _left > 0;
    final label = _sending
        ? 'Envoi…'
        : _left > 0
            ? 'Renvoyer l\'e-mail (${_left}s)'
            : 'Renvoyer l\'e-mail';
    return StickerButton(
      label: label,
      icon: Icons.refresh_rounded,
      color: Colors.white,
      textColor: TouchlyColors.ink,
      height: 50,
      onTap: disabled ? null : _resend,
    );
  }
}

/// Après l'inscription : « Vérifie ta boîte mail » (remplace le formulaire).
class CheckEmailCard extends StatelessWidget {
  final String email;
  final VoidCallback onLogin;
  final VoidCallback onEditEmail;

  const CheckEmailCard({
    super.key,
    required this.email,
    required this.onLogin,
    required this.onEditEmail,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
      decoration: BoxDecoration(
        color: TouchlyColors.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 6))],
        border: Border.all(color: Colors.white.withOpacity(0.85), width: 3),
      ),
      child: Column(children: [
        Container(
          width: 78,
          height: 78,
          decoration: touchlySticker(color: TouchlyColors.yellow, shape: BoxShape.circle, depth: 4),
          child: const Icon(Icons.mark_email_unread_rounded, color: TouchlyColors.ink, size: 40),
        ),
        const SizedBox(height: 16),
        const StickerBadge(label: 'COMPTE CRÉÉ', icon: Icons.check_circle_rounded, fontSize: 12, angle: -0.03),
        const SizedBox(height: 12),
        const Text(
          'Vérifie ta boîte mail',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: TouchlyFonts.card,
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
          ),
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'On vient d\'envoyer un lien de confirmation à\n'),
            TextSpan(
              text: email,
              style: const TextStyle(color: TouchlyColors.yellow, fontWeight: FontWeight.w800),
            ),
            const TextSpan(text: '\nClique dessus, puis reviens te connecter.'),
          ]),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.45),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: TouchlyColors.ink.withOpacity(0.35),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(children: [
            Icon(Icons.lightbulb_outline_rounded, color: TouchlyColors.yellow, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Rien reçu ? Regarde dans les spams ou l\'onglet Promotions. L\'e-mail vient de contact@touchly.shop.',
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, height: 1.35),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        StickerButton(label: 'J\'ai confirmé, je me connecte', icon: Icons.login_rounded, onTap: onLogin),
        const SizedBox(height: 12),
        ResendEmailButton(email: email),
        const SizedBox(height: 6),
        TextButton(
          onPressed: onEditEmail,
          child: const Text('Modifier mon adresse',
              style: TextStyle(color: TouchlyColors.textSub, decoration: TextDecoration.underline)),
        ),
      ]),
    );
  }
}

/// Bandeau neutre (pas rouge) : adresse pas encore confirmée, à la connexion.
class UnconfirmedEmailBanner extends StatelessWidget {
  final String email;
  const UnconfirmedEmailBanner({super.key, required this.email});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: touchlySticker(color: Colors.white, radius: 16, depth: 3),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.mark_email_unread_rounded, color: TouchlyColors.cardBlue, size: 22),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Ton adresse n\'est pas encore confirmée. Clique sur le lien reçu par e-mail, puis reconnecte-toi.',
              style: TextStyle(color: TouchlyColors.ink, fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        ResendEmailButton(email: email),
      ]),
    );
  }
}
