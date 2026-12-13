import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'dart:io' show Platform;
import 'package:touchly/core/config/app_links.dart';

// ─────────────────────────────────────────────
//  Design tokens Touchly
// ─────────────────────────────────────────────
const _yellow      = Color(0xFFFBD31F);
const _navy        = Color(0xFF0A1A4E);
const _textPrimary = Color(0xFFFFFFFF);
const _textSub     = Color(0xFFB3C8F0);

// ─────────────────────────────────────────────
//  ReviewRequestService
//  Conforme App Store (règle 5.6.1) et Google Play :
//  • la note sur le store passe UNIQUEMENT par la fenêtre native du système ;
//  • demandée après de vraies parties terminées, jamais au lancement ;
//  • jamais filtrée par une note préalable (pas de « 4-5★ → store »).
//  La fenêtre maison (étoiles + message) reste disponible depuis les
//  réglages, comme simple retour à l'équipe Touchly.
// ─────────────────────────────────────────────
class ReviewRequestService {
  ReviewRequestService._();

  static const _kGamesKey   = 'review_completed_games';
  static const _kLastAskKey = 'review_last_ask_ms';
  static const _minGames    = 3;
  static const _minDaysBetweenAsks = 120;

  /// À appeler à la fin d'une partie jouée jusqu'au bout.
  static Future<void> onGameCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final games = (prefs.getInt(_kGamesKey) ?? 0) + 1;
      await prefs.setInt(_kGamesKey, games);
      if (games < _minGames) return;

      final now = DateTime.now().millisecondsSinceEpoch;
      final last = prefs.getInt(_kLastAskKey);
      if (last != null && now - last < const Duration(days: _minDaysBetweenAsks).inMilliseconds) return;

      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      await prefs.setInt(_kLastAskKey, now);
      await review.requestReview(); // le système décide s'il l'affiche
    } catch (e) {
      debugPrint('Demande d\'avis : $e');
    }
  }

  /// « Noter l'application » (réglages) : ouvre la fiche du store.
  static Future<void> openStorePage() async {
    final review = InAppReview.instance;
    try {
      if (Platform.isIOS && AppLinks.appStoreId.isEmpty) {
        if (await review.isAvailable()) await review.requestReview();
        return;
      }
      await review.openStoreListing(appStoreId: AppLinks.appStoreId.isEmpty ? null : AppLinks.appStoreId);
    } catch (e) {
      debugPrint('Fiche du store : $e');
    }
  }

  /// Retour privé à l'équipe (étoiles + message), ouvert depuis les réglages.
  static Future<void> showFeedback(BuildContext context) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fermer',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => const ReviewRequestDialog(),
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(
              scale: Tween(begin: 0.85, end: 1.0).animate(curved),
              child: child),
        );
      },
    );
  }

  /// Enregistre l'avis dans Supabase (table app_reviews).
  /// Ne bloque jamais l'UI : les erreurs sont silencieuses côté user.
  static Future<void> saveReview({
    required int rating,
    String? feedback,
    required bool sentToStore,
  }) async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      await Supabase.instance.client.from('app_reviews').insert({
        'user_id': user?.id,
        'rating': rating,
        'feedback': feedback,
        'sent_to_store': sentToStore,
        'platform': Platform.isIOS ? 'ios' : 'android',
      });
    } catch (e) {
      debugPrint('❌ Erreur enregistrement avis: $e');
    }
  }
}

// ─────────────────────────────────────────────
//  ReviewRequestDialog
//  Étape 1 : notation étoiles
//  Étape 2a (4-5★) : redirection store natif
//  Étape 2b (1-3★) : champ feedback → Supabase
//  Étape 3 : remerciement
// ─────────────────────────────────────────────
class ReviewRequestDialog extends StatefulWidget {
  const ReviewRequestDialog({super.key});

  @override
  State<ReviewRequestDialog> createState() => _ReviewRequestDialogState();
}

enum _Step { rate, feedback, thanks }

class _ReviewRequestDialogState extends State<ReviewRequestDialog>
    with SingleTickerProviderStateMixin {
  int _rating = 0;
  _Step _step = _Step.rate;
  final _feedbackCtrl = TextEditingController();
  bool _sending = false;

  late final AnimationController _starsController;

  @override
  void initState() {
    super.initState();
    _starsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _starsController.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────
  void _onStarTap(int index) {
    HapticFeedback.lightImpact();
    setState(() => _rating = index + 1);
    // Quelle que soit la note, on passe au message (aucun tri des avis).
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted) setState(() => _step = _Step.feedback);
    });
  }

  Future<void> _sendFeedback() async {
    setState(() => _sending = true);
    await ReviewRequestService.saveReview(
      rating: _rating,
      feedback: _feedbackCtrl.text.trim().isEmpty
          ? null
          : _feedbackCtrl.text.trim(),
      sentToStore: false,
    );
    if (mounted) setState(() { _sending = false; _step = _Step.thanks; });
    // Fermeture auto après le remerciement
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _later() => Navigator.of(context).pop();

  // ── Build ─────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
        padding: EdgeInsets.only(
          left: 28, right: 28,
          // Remonte le dialog quand le clavier s'ouvre (étape feedback)
          bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? 40 : 0,
        ),
        child: Material(
          color: Colors.transparent,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF12409F), Color(0xFF0A2A6E)],
                ),
                borderRadius: BorderRadius.circular(26),
                border:
                Border.all(color: Colors.white.withOpacity(0.14), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.45),
                    blurRadius: 40,
                    offset: const Offset(0, 18),
                  ),
                  BoxShadow(
                    color: _yellow.withOpacity(0.10),
                    blurRadius: 60,
                    spreadRadius: -10,
                  ),
                ],
              ),
              child: switch (_step) {
                _Step.rate     => _buildRateStep(),
                _Step.feedback => _buildFeedbackStep(),
                _Step.thanks   => _buildThanksStep(),
              },
            ),
          ),
        ),
      ),
      ),
    );
  }

  // ── Étape 1 : étoiles ─────────────────────
  Widget _buildRateStep() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.topRight,
          child: _CloseButton(onTap: _later),
        ),
        Container(
          width: 64, height: 64,
          decoration: BoxDecoration(
            color: _yellow.withOpacity(0.12),
            shape: BoxShape.circle,
            border: Border.all(color: _yellow.withOpacity(0.30), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _yellow.withOpacity(0.25),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Center(child: Text('💛', style: TextStyle(fontSize: 30))),
        ),
        const SizedBox(height: 16),
        const Text(
          'Ton avis sur Touchly',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: TouchlyFonts.card, 
            color: _textPrimary, fontSize: 19,
            fontWeight: FontWeight.w900, letterSpacing: -0.4,
          shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Ta note et ton message arrivent directement\nà l\'équipe Touchly. Merci !',
          textAlign: TextAlign.center,
          style: TextStyle(color: _textSub, fontSize: 13, height: 1.45),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (i) {
            final anim = CurvedAnimation(
              parent: _starsController,
              curve: Interval(i * 0.12, 0.6 + i * 0.08,
                  curve: Curves.easeOutBack),
            );
            final filled = i < _rating;
            return ScaleTransition(
              scale: anim,
              child: GestureDetector(
                onTap: () => _onStarTap(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: AnimatedScale(
                    scale: filled ? 1.15 : 1.0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      filled ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 38,
                      color: filled ? _yellow : _textSub.withOpacity(0.45),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 22),
        _SecondaryButton(label: 'Plus tard', onTap: _later),
      ],
    );
  }

  // ── Étape 2b : feedback (notes 1-3) ───────
  Widget _buildFeedbackStep() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.topRight,
          child: _CloseButton(onTap: _later),
        ),
        const Text('🛠️', style: TextStyle(fontSize: 34)),
        const SizedBox(height: 12),
        const Text(
          'Merci pour ta franchise !',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: TouchlyFonts.card, 
            color: _textPrimary, fontSize: 18,
            fontWeight: FontWeight.w900, letterSpacing: -0.3,
          shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Dis-nous ce qu’on peut améliorer,\non lit tous les messages 👀',
          textAlign: TextAlign.center,
          style: TextStyle(color: _textSub, fontSize: 13, height: 1.45),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: TouchlyColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.28), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x8C000000), offset: Offset(0, 4))],
          ),
          child: TextField(
            controller: _feedbackCtrl,
            maxLines: 4,
            maxLength: 500,
            style: const TextStyle(color: _textPrimary, fontSize: 13),
            cursorColor: _yellow,
            decoration: InputDecoration(
              hintText: 'Ex : les questions sont trop dures, il manque…',
              hintStyle:
              TextStyle(color: _textSub.withOpacity(0.5), fontSize: 13),
              counterStyle:
              TextStyle(color: _textSub.withOpacity(0.4), fontSize: 10),
              contentPadding: const EdgeInsets.all(14),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: _sending ? null : _sendFeedback,
          child: Container(
            width: double.infinity, height: 50,
            decoration: BoxDecoration(
              gradient:
              const LinearGradient(colors: [_yellow, Color(0xFFE2B60E)]),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: _yellow.withOpacity(0.40),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Center(
              child: _sending
                  ? const SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: _navy),
              )
                  : const Text(
                '📨  Envoyer mon retour',
                style: TextStyle(
                  color: _navy, fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Étape 3 : merci ───────────────────────
  Widget _buildThanksStep() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('🙏', style: TextStyle(fontSize: 42)),
          SizedBox(height: 12),
          Text(
            'Merci beaucoup !',
            style: TextStyle(fontFamily: TouchlyFonts.card, 
              color: _textPrimary, fontSize: 18,
              fontWeight: FontWeight.w900,
            shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Ton retour a bien été envoyé.',
            style: TextStyle(color: _textSub, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Petits widgets partagés
// ─────────────────────────────────────────────
class _CloseButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CloseButton({required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 30, height: 30,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withOpacity(0.12), width: 1),
      ),
      child: const Icon(Icons.close_rounded, color: _textSub, size: 16),
    ),
  );
}

class _SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _SecondaryButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: double.infinity, height: 46,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withOpacity(0.12), width: 1),
      ),
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            color: _textSub, fontSize: 13, fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}