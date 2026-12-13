import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/features/auth/pages/login_page.dart';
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
const _errorColor    = Color(0xFFFF7A66);
const _successColor  = Color(0xFF5DB74A);
// ─────────────────────────────────────────────

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _passwordController = TextEditingController();
  final _confirmController  = TextEditingController();
  final _passwordFocus      = FocusNode();
  final _confirmFocus       = FocusNode();

  bool _isLoading = false;
  bool _obscure1  = true;
  bool _obscure2  = true;
  String? _errorMessage;

  bool get _match =>
      _confirmController.text.isNotEmpty &&
          _passwordController.text == _confirmController.text;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(() => setState(() {}));
    _confirmController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (_passwordController.text.length < 6) {
      setState(() => _errorMessage = "6 caractères minimum");
      return;
    }
    if (!_match) {
      setState(() => _errorMessage = "Les mots de passe ne correspondent pas");
      return;
    }
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _passwordController.text),
      );
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
            (_) => false,
      );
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
                    // Back button
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _BackBtn(onTap: () => Navigator.pop(context)),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── Icône ─────────────────────
                            Container(
                              width: 56, height: 56,
                              decoration: BoxDecoration(
                                color: Color.lerp(TouchlyColors.surface, _yellow, 0.3),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: _yellow, width: 2),
                                boxShadow: [BoxShadow(color: Color.lerp(_yellow, TouchlyColors.ink, 0.55)!, offset: const Offset(0, 4))],
                              ),
                              child: const Icon(Icons.lock_reset_rounded,
                                  color: _yellow, size: 28),
                            ),
                            const SizedBox(height: 24),

                            const Text(
                              "Nouveau mot de passe",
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
                              "Choisis un mot de passe solide pour sécuriser ton compte.",
                              style: TextStyle(
                                  color: _textSub, fontSize: 14, height: 1.5),
                            ),
                            const SizedBox(height: 36),

                            // ── Error banner ───────────────
                            if (_errorMessage != null) ...[
                              _ErrorBanner(message: _errorMessage!),
                              const SizedBox(height: 24),
                            ],

                            // ── Carte formulaire ───────────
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
                                  // Nouveau mot de passe
                                  const _FieldLabel("Nouveau mot de passe"),
                                  const SizedBox(height: 6),
                                  _PasswordField(
                                    controller: _passwordController,
                                    focusNode: _passwordFocus,
                                    hint: "Min. 6 caractères",
                                    prefixIcon: Icons.lock_outline_rounded,
                                    obscure: _obscure1,
                                    onToggleObscure: () =>
                                        setState(() => _obscure1 = !_obscure1),
                                    textInputAction: TextInputAction.next,
                                    onSubmitted: (_) =>
                                        _confirmFocus.requestFocus(),
                                  ),
                                  const SizedBox(height: 20),

                                  // Confirmation
                                  const _FieldLabel("Confirmer le mot de passe"),
                                  const SizedBox(height: 6),
                                  _PasswordField(
                                    controller: _confirmController,
                                    focusNode: _confirmFocus,
                                    hint: "••••••••",
                                    prefixIcon: Icons.shield_outlined,
                                    obscure: _obscure2,
                                    onToggleObscure: () =>
                                        setState(() => _obscure2 = !_obscure2),
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) =>
                                    _isLoading ? null : _updatePassword(),
                                    matchIcon: _confirmController.text.isNotEmpty
                                        ? (_match
                                        ? Icons.check_circle_outline_rounded
                                        : Icons.cancel_outlined)
                                        : null,
                                    matchColor: _match ? _successColor : _errorColor,
                                  ),

                                  // Indicateur de correspondance
                                  if (_confirmController.text.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Icon(
                                          _match
                                              ? Icons.check_rounded
                                              : Icons.close_rounded,
                                          color: _match
                                              ? _successColor
                                              : _errorColor,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _match
                                              ? "Les mots de passe correspondent"
                                              : "Les mots de passe ne correspondent pas",
                                          style: TextStyle(
                                            color: _match
                                                ? _successColor
                                                : _errorColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],

                                  const SizedBox(height: 28),

                                  // Bouton
                                  _PrimaryBtn(
                                    label: "Enregistrer le mot de passe",
                                    isLoading: _isLoading,
                                    onTap: _isLoading ? null : _updatePassword,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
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

class _PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final IconData prefixIcon;
  final bool obscure;
  final VoidCallback onToggleObscure;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final IconData? matchIcon;
  final Color? matchColor;

  const _PasswordField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.prefixIcon,
    required this.obscure,
    required this.onToggleObscure,
    required this.textInputAction,
    this.onSubmitted,
    this.matchIcon,
    this.matchColor,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscure,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      cursorColor: TouchlyColors.ink,
      style: const TextStyle(
        color: TouchlyColors.ink,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: _fieldIcon, fontSize: 14),
        filled: true,
        fillColor: Colors.white,
        prefixIcon: Icon(prefixIcon, color: _fieldIcon, size: 20),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (matchIcon != null)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Icon(matchIcon, color: matchColor, size: 18),
              ),
            IconButton(
              icon: Icon(
                obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: _fieldIcon,
                size: 20,
              ),
              onPressed: onToggleObscure,
            ),
          ],
        ),
        contentPadding:
        const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: TouchlyColors.ink, width: 2.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: TouchlyColors.brandYellowDeep, width: 3),
        ),
      ),
    );
  }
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