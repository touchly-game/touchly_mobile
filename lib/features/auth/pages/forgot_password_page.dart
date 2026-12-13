import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

// ─────────────────────────────────────────────
//  Design tokens Touchly
// ─────────────────────────────────────────────
const _bgLight       = Color(0xFF2979FF);
const _yellow        = Color(0xFFFBD31F);
const _textPrimary   = Color(0xFFFFFFFF);
const _textSub       = Color(0xFFB3C8F0);
const _fieldIcon    = Color(0x8C0B1030); // icônes et indices des champs blancs
const _successColor  = Color(0xFF5DB74A);
// ─────────────────────────────────────────────

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailController = TextEditingController();
  final _emailFocus      = FocusNode();
  bool _isLoading  = false;
  bool _emailSent  = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        _emailController.text.trim(),
        redirectTo: 'touchly://reset-password',
      );
      if (mounted) setState(() => _emailSent = true);
    } on AuthException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (_) {
      if (mounted) setState(() => _errorMessage = "Une erreur est survenue");
    }
    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF1A5AE8), Color(0xFF0A2A6E), Color(0xFF050614)],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: Stack(
          children: [
            // Lueurs d'ambiance
            Positioned(
              top: -60, right: -40,
              child: Container(
                width: 220, height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _yellow.withOpacity(0.07),
                ),
              ),
            ),
            Positioned(
              bottom: 80, left: -50,
              child: Container(
                width: 180, height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _bgLight.withOpacity(0.12),
                ),
              ),
            ),
            GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: SafeArea(
                child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.form,
                child: Column(
                  children: [
                    // ── Back button ───────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _BackBtn(onTap: () => Navigator.pop(context)),
                      ),
                    ),
                    Expanded(
                      child: _emailSent
                          ? _SuccessView(onBack: () => Navigator.pop(context))
                          : _FormView(
                        emailController: _emailController,
                        emailFocus: _emailFocus,
                        isLoading: _isLoading,
                        errorMessage: _errorMessage,
                        onSend: _sendResetEmail,
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Vue succès
// ─────────────────────────────────────────────
class _SuccessView extends StatelessWidget {
  final VoidCallback onBack;
  const _SuccessView({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Icône succès avec halo
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 110, height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _successColor.withOpacity(0.06),
                ),
              ),
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _successColor.withOpacity(0.12),
                  border: Border.all(
                      color: _successColor.withOpacity(0.3), width: 1),
                ),
                child: const Icon(
                  Icons.mark_email_read_outlined,
                  color: _successColor,
                  size: 36,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          const Text(
            "Email envoyé !",
            style: TextStyle(fontFamily: TouchlyFonts.card, 
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: _textPrimary,
              letterSpacing: -0.5,
            shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            "Vérifie ta boîte mail et clique sur le lien pour réinitialiser ton mot de passe.\n\nLe lien expire dans 1 heure.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _textSub,
              fontSize: 14,
              height: 1.65,
            ),
          ),
          const SizedBox(height: 48),
          _PrimaryBtn(
            label: "Retour à la connexion",
            onTap: onBack,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Vue formulaire
// ─────────────────────────────────────────────
class _FormView extends StatelessWidget {
  final TextEditingController emailController;
  final FocusNode emailFocus;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onSend;

  const _FormView({
    required this.emailController,
    required this.emailFocus,
    required this.isLoading,
    required this.errorMessage,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icône
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(
              color: Color.lerp(TouchlyColors.surface, _yellow, 0.3),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _yellow, width: 2),
              boxShadow: [BoxShadow(color: Color.lerp(_yellow, TouchlyColors.ink, 0.55)!, offset: const Offset(0, 4))],
            ),
            child: const Icon(Icons.lock_reset_rounded, color: _yellow, size: 28),
          ),
          const SizedBox(height: 24),

          const Text(
            "Mot de passe oublié ?",
            style: TextStyle(fontFamily: TouchlyFonts.card, 
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: _textPrimary,
              letterSpacing: -0.5,
            shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Saisis ton email et on t'envoie un lien pour en créer un nouveau.",
            style: TextStyle(color: _textSub, fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 36),

          // Error banner
          if (errorMessage != null) ...[
            _ErrorBanner(message: errorMessage!),
            const SizedBox(height: 20),
          ],

          // Carte formulaire
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: TouchlyColors.surface,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 6))],
              border: Border.all(color: Colors.white.withOpacity(0.85), width: 3),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldLabel("Email"),
                const SizedBox(height: 6),
                TextField(
                  controller: emailController,
                  focusNode: emailFocus,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => isLoading ? null : onSend(),
                  cursorColor: TouchlyColors.ink,
                  style: const TextStyle(
        color: TouchlyColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: "ton@email.com",
                    hintStyle: const TextStyle(color: _fieldIcon, fontSize: 14),
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: const Icon(Icons.mail_outline_rounded,
                        color: _fieldIcon, size: 20),
                    contentPadding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 16),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: TouchlyColors.ink, width: 2.5),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                      const BorderSide(color: TouchlyColors.brandYellowDeep, width: 3),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _PrimaryBtn(
                  label: "Envoyer le lien",
                  isLoading: isLoading,
                  onTap: isLoading ? null : onSend,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Widgets locaux
// ─────────────────────────────────────────────

class _BackBtn extends StatelessWidget {
  final VoidCallback onTap;
  const _BackBtn({required this.onTap});

  @override
  Widget build(BuildContext context) => TouchlyBackButton(onTap: onTap);
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontFamily: TouchlyFonts.card,
          fontWeight: FontWeight.w800,
          fontSize: 14.5,
          color: Colors.white,
          shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 1.5))],
        ),
      );
}

class _PrimaryBtn extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback? onTap;

  const _PrimaryBtn({
    required this.label,
    this.isLoading = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => StickerButton(
        label: label,
        loading: isLoading,
        onTap: isLoading ? null : onTap,
      );
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: touchlySticker(color: TouchlyColors.brandRed, radius: 16, depth: 3),
        child: Row(children: [
          const Icon(Icons.error_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
          ),
        ]),
      );
}