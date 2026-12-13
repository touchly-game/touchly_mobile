import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/services/demo_theme_memory.dart';
import 'package:touchly/features/home/pages/home_page.dart';
import 'package:touchly/features/auth/pages/login_page.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/core/config/app_links.dart';
import 'package:touchly/features/legal/terms_page.dart';
import 'package:touchly/features/auth/widgets/check_email_card.dart';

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

/// Inscription libre : prénom, nom, e-mail, mot de passe.
/// (Le code de la boîte Touchly s'active sur touchly.shop, pas dans l'appli.)
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage>
    with SingleTickerProviderStateMixin {
  final firstNameController       = TextEditingController();
  final lastNameController        = TextEditingController();
  final emailController           = TextEditingController();
  final passwordController        = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final supabase                  = Supabase.instance.client;

  final _firstNameFocus = FocusNode();
  final _lastNameFocus  = FocusNode();
  final _emailFocus     = FocusNode();
  final _passwordFocus  = FocusNode();
  final _confirmFocus   = FocusNode();

  bool isLoading       = false;
  bool _obscurePass    = true;
  bool _obscureConfirm = true;
  String? errorMessage;

  /// Adresse en attente de confirmation (affiche « Vérifie ta boîte mail »).
  String? _pendingEmail;

  late final AnimationController _btnCtrl;
  late final Animation<double>   _btnScale;


  int get _passwordStrength {
    final p = passwordController.text;
    if (p.isEmpty) return 0;
    int s = 0;
    if (p.length >= 8) s++;
    if (p.contains(RegExp(r'[A-Z]'))) s++;
    if (p.contains(RegExp(r'[0-9]'))) s++;
    if (p.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]'))) s++;
    return s;
  }

  String get _strengthLabel {
    switch (_passwordStrength) {
      case 1: return 'Faible';
      case 2: return 'Moyen';
      case 3: return 'Bon';
      case 4: return 'Fort';
      default: return '';
    }
  }

  Color get _strengthColor {
    switch (_passwordStrength) {
      case 1: return _errorColor;
      case 2: return const Color(0xFFE2B60E);
      case 3: return _successColor;
      default: return _successColor;
    }
  }

  bool get _passwordsMatch =>
      confirmPasswordController.text.isNotEmpty &&
          passwordController.text == confirmPasswordController.text;

  @override
  void initState() {
    super.initState();

    _btnCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _btnScale = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _btnCtrl, curve: Curves.easeOut),
    );

    passwordController.addListener(() => setState(() {}));
    confirmPasswordController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    _firstNameFocus.dispose();
    _lastNameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    _btnCtrl.dispose();
    super.dispose();
  }

  Future<void> createAccount() async {
    setState(() { errorMessage = null; isLoading = true; });
    try {
      if (firstNameController.text.trim().isEmpty) {
        throw Exception('Saisis ton prénom.');
      }
      if (lastNameController.text.trim().isEmpty) {
        throw Exception('Saisis ton nom.');
      }
      if (emailController.text.trim().isEmpty) {
        throw Exception('Saisis ton adresse email.');
      }
      if (passwordController.text.length < 6) {
        throw Exception("Le mot de passe doit contenir au moins 6 caractères.");
      }
      if (passwordController.text != confirmPasswordController.text) {
        throw Exception("Les mots de passe ne correspondent pas.");
      }

      // Le profil (app_users) est créé côté serveur à l'inscription
      // (trigger SQL), même si la confirmation par email est activée.
      final authRes = await supabase.auth.signUp(
        email:    emailController.text.trim(),
        password: passwordController.text,
        // Après le clic dans l'e-mail : page « Adresse confirmée » du site
        emailRedirectTo: AppLinks.emailConfirmed,
        data: {
          'first_name': firstNameController.text.trim(),
          'last_name':  lastNameController.text.trim(),
        },
      );
      if (authRes.user == null) throw Exception("Impossible de créer le compte.");

      if (authRes.session == null) {
        // Confirmation par email activée : pas encore de session.
        if (!mounted) return;
        setState(() => _pendingEmail = emailController.text.trim());
        return;
      }

      // ── Récupère l'ID du thème démo (Pokémon) ─────────────────────
      final demoThemeId = await DemoThemeMemory.read();

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => GameHomePage(demoThemeId: demoThemeId),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) setState(() => errorMessage = _authError(e.message));
    } catch (e) {
      if (mounted) {
        setState(() => errorMessage = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  String _authError(String message) {
    final m = message.toLowerCase();
    if (m.contains('already registered') || m.contains('already been registered')) {
      return 'Un compte existe déjà avec cet email.';
    }
    if (m.contains('database error')) {
      return 'Inscription impossible pour le moment. Réessaie dans un instant.';
    }
    if (m.contains('password')) return 'Mot de passe trop faible (6 caractères minimum).';
    if (m.contains('email')) return 'Adresse email invalide.';
    return message;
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
            Positioned(
              top: -60, right: -40,
              child: _GlowBlob(size: 220, color: _yellow.withOpacity(0.10)),
            ),
            Positioned(
              bottom: 120, left: -50,
              child: _GlowBlob(size: 180, color: _bgLight.withOpacity(0.15)),
            ),
            GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: SafeArea(
                child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.form,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(height: 32),

                      // Logo
                      _LogoCompact(),
                      const SizedBox(height: 24),

                      const Text(
                        "Rejoins l'aventure !",
                        style: TextStyle(fontFamily: TouchlyFonts.card, 
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: _textPrimary,
                          letterSpacing: -0.5,
                        shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "Quelques secondes et tu es dans la partie",
                        style: TextStyle(fontSize: 14, color: _textSub),
                      ),
                      const SizedBox(height: 32),

                      // ── Formulaire ─────────────────────
                      _pendingEmail != null
                          ? CheckEmailCard(
                              email: _pendingEmail!,
                              onLogin: () => Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(builder: (_) => const LoginPage()),
                              ),
                              onEditEmail: () => setState(() => _pendingEmail = null),
                            )
                          : Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: TouchlyColors.surface,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 6))],
                          border: Border.all(color: Colors.white.withOpacity(0.85), width: 3),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [

                            // ── Section 1 : Identité ───────
                            _SectionHeader(
                              label: "Ton identité",
                              icon: Icons.person_outline_rounded,
                              color: _yellow,
                            ),
                            const SizedBox(height: 12),

                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      const _TLabel("Prénom"),
                                      const SizedBox(height: 6),
                                      _TField(
                                        controller: firstNameController,
                                        focusNode: _firstNameFocus,
                                        hint: "Jean",
                                        prefixIcon:
                                        Icons.person_outline_rounded,
                                        textInputAction: TextInputAction.next,
                                        onSubmitted: (_) =>
                                            _lastNameFocus.requestFocus(),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      const _TLabel("Nom"),
                                      const SizedBox(height: 6),
                                      _TField(
                                        controller: lastNameController,
                                        focusNode: _lastNameFocus,
                                        hint: "Dupont",
                                        prefixIcon: Icons.badge_outlined,
                                        textInputAction: TextInputAction.next,
                                        onSubmitted: (_) =>
                                            _emailFocus.requestFocus(),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),
                            const _TLabel("Email"),
                            const SizedBox(height: 6),
                            _TField(
                              controller: emailController,
                              focusNode: _emailFocus,
                              hint: "ton@email.com",
                              keyboardType: TextInputType.emailAddress,
                              prefixIcon: Icons.mail_outline_rounded,
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) => _passwordFocus.requestFocus(),
                            ),

                            const SizedBox(height: 28),

                            // ── Section 3 : Sécurité ───────────
                            _SectionHeader(
                              label: "Sécurité",
                              icon: Icons.lock_outline_rounded,
                              color: _yellow,
                            ),
                            const SizedBox(height: 12),

                            const _TLabel("Mot de passe"),
                            const SizedBox(height: 6),
                            _TField(
                              controller: passwordController,
                              focusNode: _passwordFocus,
                              hint: "Min. 6 caractères",
                              obscureText: _obscurePass,
                              prefixIcon: Icons.lock_outline_rounded,
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) => _confirmFocus.requestFocus(),
                              suffix: IconButton(
                                icon: Icon(
                                  _obscurePass
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: _fieldIcon,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setState(() => _obscurePass = !_obscurePass),
                              ),
                            ),

                            if (passwordController.text.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              _PasswordStrengthBar(
                                strength: _passwordStrength,
                                label: _strengthLabel,
                                color: _strengthColor,
                              ),
                            ],

                            const SizedBox(height: 16),
                            const _TLabel("Confirmer le mot de passe"),
                            const SizedBox(height: 6),
                            _TField(
                              controller: confirmPasswordController,
                              focusNode: _confirmFocus,
                              hint: "••••••••",
                              obscureText: _obscureConfirm,
                              prefixIcon: Icons.shield_outlined,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) =>
                              isLoading ? null : createAccount(),
                              suffix: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (confirmPasswordController
                                      .text.isNotEmpty)
                                    Icon(
                                      _passwordsMatch
                                          ? Icons.check_circle_outline_rounded
                                          : Icons.cancel_outlined,
                                      color: _passwordsMatch
                                          ? _successColor
                                          : _errorColor,
                                      size: 18,
                                    ),
                                  IconButton(
                                    icon: Icon(
                                      _obscureConfirm
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: _fieldIcon,
                                      size: 20,
                                    ),
                                    onPressed: () => setState(() =>
                                    _obscureConfirm = !_obscureConfirm),
                                  ),
                                ],
                              ),
                            ),

                            if (errorMessage != null) ...[
                              const SizedBox(height: 20),
                              _ErrorBanner(message: errorMessage!),
                            ],

                            const SizedBox(height: 24),

                            _AnimatedButton(
                              label: "Créer mon compte",
                              isLoading: isLoading,
                              btnCtrl: _btnCtrl,
                              btnScale: _btnScale,
                              onTap: isLoading ? null : createAccount,
                            ),
                            const SizedBox(height: 14),
                            // Information légale (RGPD) avec liens cliquables
                            Wrap(
                              alignment: WrapAlignment.center,
                              children: [
                                const Text('En créant ton compte, tu acceptes les ',
                                    style: TextStyle(color: _textSub, fontSize: 12.5)),
                                GestureDetector(
                                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsPage())),
                                  child: const Text("conditions d'utilisation",
                                      style: TextStyle(
                                          color: _yellow,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.underline,
                                          decorationColor: _yellow)),
                                ),
                                const Text(' et la ', style: TextStyle(color: _textSub, fontSize: 12.5)),
                                GestureDetector(
                                  onTap: () => AppLinks.open(context, AppLinks.privacyPolicy),
                                  child: const Text('politique de confidentialité',
                                      style: TextStyle(
                                          color: _yellow,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.underline,
                                          decorationColor: _yellow)),
                                ),
                                const Text('.', style: TextStyle(color: _textSub, fontSize: 12.5)),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "Déjà un compte ? ",
                            style: TextStyle(color: _textSub, fontSize: 14),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const LoginPage()),
                            ),
                            child: const Text(
                              "Se connecter",
                              style: TextStyle(
                                color: _yellow,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 40),
                    ],
                  ),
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
//  Widgets
// ─────────────────────────────────────────────

class _GlowBlob extends StatelessWidget {
  final double size;
  final Color color;
  const _GlowBlob({required this.size, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    width: size, height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

class _LogoCompact extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 100, height: 100,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                  color: _yellow.withOpacity(0.25),
                  blurRadius: 60, spreadRadius: 10),
              BoxShadow(
                  color: Colors.white.withOpacity(0.06),
                  blurRadius: 40, spreadRadius: 5),
            ],
          ),
        ),
        Image.asset(
          'lib/assets/images/logo_touchly.png',
          width: 180,
          fit: BoxFit.contain,
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  const _SectionHeader(
      {required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: color, size: 15),
      const SizedBox(width: 6),
      Text(label,
          style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700,
            color: color, letterSpacing: 0.8,
          )),
      const SizedBox(width: 10),
      Expanded(
          child: Container(
              height: 0.5,
              color: Colors.white.withOpacity(0.15))),
    ],
  );
}

class _TLabel extends StatelessWidget {
  final String text;
  const _TLabel(this.text);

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

class _TField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final bool obscureText;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final IconData prefixIcon;
  final Widget? suffix;

  const _TField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    required this.prefixIcon,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    focusNode: focusNode,
    obscureText: obscureText,
    keyboardType: keyboardType,
    textInputAction: textInputAction,
    onSubmitted: onSubmitted,
    style: const TextStyle(
        color: TouchlyColors.ink, fontSize: 15, fontWeight: FontWeight.w600),
    cursorColor: TouchlyColors.ink,
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _fieldIcon, fontSize: 14),
      filled: true,
      fillColor: Colors.white,
      prefixIcon: Icon(prefixIcon, color: _fieldIcon, size: 20),
      suffixIcon: suffix,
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

class _PasswordStrengthBar extends StatelessWidget {
  final int strength;
  final String label;
  final Color color;
  const _PasswordStrengthBar({
    required this.strength,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: List.generate(4, (i) => Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
            height: 3,
            decoration: BoxDecoration(
              color: i < strength
                  ? color
                  : Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        )),
      ),
      const SizedBox(height: 4),
      Text(label,
          style: TextStyle(
              fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    ],
  );
}

class _AnimatedButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final AnimationController btnCtrl;
  final Animation<double> btnScale;
  final VoidCallback? onTap;

  const _AnimatedButton({
    required this.label,
    required this.isLoading,
    required this.btnCtrl,
    required this.btnScale,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => StickerButton(
        label: label,
        loading: isLoading,
        height: 58,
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