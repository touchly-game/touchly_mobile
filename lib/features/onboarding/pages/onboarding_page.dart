import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/features/auth/pages/login_page.dart';
import 'package:touchly/features/auth/pages/register_page.dart';
import 'package:touchly/features/demo/pages/demo_game_page.dart';
import 'package:touchly/features/onboarding/widgets/theme_carousel.dart';
import 'package:touchly/features/onboarding/widgets/theme_illustrations.dart';
import 'package:touchly/features/settings/pages/rules_settings_page.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

// ─────────────────────────────────────────────
//  Écran d'accueil (premier écran de l'appli)
//  Charte : jaune / rouge du logo, bleus de l'appli, marine du site.
// ─────────────────────────────────────────────
const _textSub = Color(0xFFB3C8F0);

const List<String> _demoThemeNames = [
  'Culture Générale',
  'Sport & Champions',
  'Science & Nature',
];

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> with TickerProviderStateMixin {
  /// Balancement du logo, rayons, mains (boucle lente).
  late final AnimationController _idle;
  /// « Claque » des mains quand on change de thème.
  late final AnimationController _grab;
  /// Rebond du logo quand on le touche.
  late final AnimationController _squish;
  bool _reduceMotion = false;

  // ── Thèmes de démo ─────────────────────────
  List<AppTheme> _themes = [];
  bool _loadingThemes = true;
  String? _themesError;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(vsync: this, duration: const Duration(seconds: 8));
    _grab = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _squish = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
    _loadThemes();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.of(context).disableAnimations;
    if (_reduceMotion) {
      _idle.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    _grab.dispose();
    _squish.dispose();
    super.dispose();
  }

  Future<void> _loadThemes() async {
    setState(() {
      _loadingThemes = true;
      _themesError = null;
    });
    try {
      final data = await Supabase.instance.client
          .from('themes')
          .select('*')
          .inFilter('name', _demoThemeNames)
          .eq('is_active', true) as List;

      final fetched = data.map((e) => AppTheme.fromMap(e as Map<String, dynamic>)).toList();

      // Réordonne selon _demoThemeNames pour un affichage prévisible.
      fetched.sort((a, b) => _demoThemeNames.indexOf(a.name).compareTo(_demoThemeNames.indexOf(b.name)));

      if (mounted) {
        setState(() {
          _themes = fetched;
          _selectedIndex = 0;
          _loadingThemes = false;
          if (_themes.isEmpty) {
            _themesError = 'Aucun thème disponible pour le moment.';
          }
        });
      }
    } catch (e) {
      debugPrint('Erreur chargement thèmes carrousel: $e');
      if (mounted) {
        setState(() {
          _loadingThemes = false;
          final m = e.toString().toLowerCase();
          _themesError = m.contains('socketexception') || m.contains('failed host lookup') || m.contains('clientexception')
              ? 'Pas de connexion internet. Vérifie ton réseau puis réessaie.'
              : 'Impossible de charger les thèmes.';
        });
      }
    }
  }

  /// Logique de lancement de la démo — inchangée.
  void _startDemo() {
    if (_themes.isEmpty) return;
    HapticFeedback.mediumImpact();
    final theme = _themes[_selectedIndex.clamp(0, _themes.length - 1)];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DemoGamePage(
          themeId: theme.id,
          themeName: theme.name,
          onUnlock: () {
            Navigator.pushReplacement(context, MaterialPageRoute(
              builder: (_) => const RegisterPage(),
            ));
          },
        ),
      ),
    );
  }

  void _openLogin() {
    HapticFeedback.mediumImpact();
    Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage()));
  }

  void _openRules() {
    HapticFeedback.selectionClick();
    Navigator.push(context, MaterialPageRoute(builder: (_) => const RulesSettingsPage()));
  }

  void _onThemeChanged(int i) {
    setState(() => _selectedIndex = i);
    if (!_reduceMotion) _grab.forward(from: 0);
  }

  void _tapLogo() {
    HapticFeedback.lightImpact();
    if (!_reduceMotion) _squish.forward(from: 0);
    _grab.forward(from: 0);
  }

  ThemeVisual _visualOf(AppTheme t) => ThemeVisual.fromName(t.name, emoji: t.emoji);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final accent = _themes.isEmpty
        ? TouchlyColors.brandYellow
        : _visualOf(_themes[_selectedIndex.clamp(0, _themes.length - 1)]).accent;
    final logoHeight = (size.height * 0.115).clamp(62.0, 112.0);
    const headerTop = 8.0;

    return Scaffold(
      backgroundColor: TouchlyColors.night,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [TouchlyColors.bgTop, TouchlyColors.bgDark, TouchlyColors.night],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: Stack(
          children: [
            // Trames de points BD dans les coins (dessinées une seule fois)
            const Positioned.fill(
              child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _HalftonePainter()))),
            ),
            // Halo d'ambiance qui prend la couleur du thème actif
            Positioned(
              left: -size.width * 0.3,
              right: -size.width * 0.3,
              top: size.height * 0.3,
              height: size.width * 1.6,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [accent.withOpacity(0.22), accent.withOpacity(0.0)]),
                  ),
                ),
              ),
            ),
            // Mains élastiques qui dépassent des bords (jeu physique)
            _PeekingHands(
              idle: _idle,
              grab: _grab,
              redPalm: Offset(30, topInset + headerTop + logoHeight * 0.55),
              yellowPalm: Offset(size.width - 30, topInset + headerTop + logoHeight + 58),
            ),

            SafeArea(
              child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.content,
                child: Column(
                children: [
                  // ── EN-TÊTE : logo + accroche ──────
                  const SizedBox(height: headerTop),
                  _BouncyLogo(
                    height: logoHeight,
                    idle: _idle,
                    squish: _squish,
                    animate: !_reduceMotion,
                    onTap: _tapLogo,
                  ),
                  const SizedBox(height: 8),
                  const _TaglineSticker('ATTRAPE. ESQUIVE. GAGNE !'),

                  // ── TITRE ──────────────────────
                  const SizedBox(height: 14),
                  const Text(
                    'Choisis ton thème',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: TouchlyFonts.display,
                      color: Colors.white,
                      fontSize: 29,
                      height: 1.05,
                      shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 3))],
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bolt_rounded, size: 15, color: TouchlyColors.brandYellow),
                      SizedBox(width: 3),
                      Text(
                        'Partie test gratuite · sans inscription',
                        style: TextStyle(color: _textSub, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),

                  // ── CARROUSEL ──────────────────
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 450),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween(begin: 0.96, end: 1.0).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _buildCarouselBody(),
                    ),
                  ),

                  // ── CONNEXION (mise en avant) ──────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 14),
                    child: Column(
                      children: [
                        const Text(
                          'Tu as déjà un compte ?',
                          style: TextStyle(color: _textSub, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        _LoginButton(onTap: _openLogin, animate: !_reduceMotion),
                      ],
                    ),
                  ),
                ],
              ),
              ),
            ),

            // ── Règles & paramètres (coin haut droit) ──
            Positioned(
              top: topInset + headerTop,
              right: 14,
              child: _CornerButton(
                icon: Icons.tune_rounded,
                label: 'Règles & paramètres',
                onTap: _openRules,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCarouselBody() {
    if (_loadingThemes) {
      return const _CarouselSkeleton(key: ValueKey('loading'));
    }

    if (_themesError != null || _themes.isEmpty) {
      return Center(
        key: const ValueKey('error'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off_rounded, color: _textSub, size: 32),
            const SizedBox(height: 10),
            Text(
              _themesError ?? 'Aucun thème disponible.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textSub, fontSize: 13),
            ),
            const SizedBox(height: 14),
            _GhostPill(icon: Icons.refresh_rounded, label: 'Réessayer', onTap: _loadThemes),
          ]),
        ),
      );
    }

    return InfiniteThemeCarousel(
      key: ValueKey('carousel-${_themes.length}'),
      visuals: _themes.map(_visualOf).toList(),
      initialIndex: _selectedIndex,
      onIndexChanged: _onThemeChanged,
      onStart: (i) {
        _selectedIndex = i;
        _startDemo();
      },
    );
  }
}

// ─────────────────────────────────────────────
//  Logo : rayons BD qui tournent, léger balancement,
//  rebond élastique au toucher
// ─────────────────────────────────────────────

class _BouncyLogo extends StatelessWidget {
  final double height;
  final AnimationController idle;
  final AnimationController squish;
  final bool animate;
  final VoidCallback onTap;

  const _BouncyLogo({
    required this.height,
    required this.idle,
    required this.squish,
    required this.animate,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'lib/assets/images/logo_touchly.png',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Touchly',
    );
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Explosion BD derrière le logo
            Positioned(
              left: -height * 0.9,
              right: -height * 0.9,
              top: -height * 0.55,
              bottom: -height * 0.55,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: idle,
                    builder: (context, _) => CustomPaint(
                      painter: _BurstPainter(turn: animate ? idle.value : 0),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: Listenable.merge([idle, squish]),
              child: logo,
              builder: (context, child) {
                final t = animate ? idle.value : 0.0;
                final wobble = math.sin(t * 2 * math.pi * 2);
                final s = squish.value;
                // Gros rebond puis petites oscillations amorties.
                final bounce = s == 0 ? 0.0 : math.sin(s * math.pi * 3) * (1 - s) * 0.14;
                return Transform.translate(
                  offset: Offset(0, -2.5 * wobble),
                  child: Transform.rotate(
                    angle: 0.022 * wobble,
                    child: Transform.scale(scaleX: 1 + bounce, scaleY: 1 - bounce * 0.7, child: child),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  final double turn; // 0 → 1
  const _BurstPainter({required this.turn});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2;
    const spikes = 14;
    final path = Path();
    for (var i = 0; i < spikes * 2; i++) {
      final a = turn * 2 * math.pi / spikes + i * math.pi / spikes;
      final rr = i.isEven ? r : r * 0.62;
      final p = c + Offset(math.cos(a) * rr * (size.width / size.height).clamp(1.0, 1.6), math.sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(colors: [
          TouchlyColors.brandYellow.withOpacity(0.22),
          TouchlyColors.brandYellow.withOpacity(0.06),
          TouchlyColors.brandYellow.withOpacity(0.0),
        ], stops: const [0.0, 0.6, 1.0])
            .createShader(Rect.fromCircle(center: c, radius: r * 1.2)),
    );
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.turn != turn;
}

// ─────────────────────────────────────────────
//  Accroche « autocollant » (texte du site touchly.shop)
// ─────────────────────────────────────────────

class _TaglineSticker extends StatelessWidget {
  final String text;
  const _TaglineSticker(this.text);

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.035,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: TouchlyColors.brandYellow,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: TouchlyColors.ink, width: 2),
          boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 3))],
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: TouchlyFonts.display,
            color: TouchlyColors.ink,
            fontSize: 13.5,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Mains élastiques : rouge à gauche, jaune à droite.
//  Elles respirent doucement et « claquent » vers le centre
//  à chaque changement de thème (ou quand on touche le logo).
// ─────────────────────────────────────────────

class _PeekingHands extends StatelessWidget {
  final AnimationController idle;
  final AnimationController grab;
  final Offset redPalm;
  final Offset yellowPalm;

  const _PeekingHands({
    required this.idle,
    required this.grab,
    required this.redPalm,
    required this.yellowPalm,
  });

  static const _dir = 'lib/assets/images/hands';

  /// 0 → 1 rapidement (la main s'étire), puis retour élastique.
  static double _grabCurve(double t) {
    if (t <= 0 || t >= 1) return 0;
    if (t < 0.22) return Curves.easeOut.transform(t / 0.22);
    return 1 - Curves.elasticOut.transform((t - 0.22) / 0.78);
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: Listenable.merge([idle, grab]),
          builder: (context, _) {
            final breath = math.sin(idle.value * 2 * math.pi * 3);
            final g = _grabCurve(grab.value);
            return Stack(clipBehavior: Clip.none, children: [
              _hand(
                asset: '$_dir/hand_red.png',
                width: 150,
                aspect: 333 / 720,
                pivot: const Offset(0.855, 0.366),
                flip: false,
                palm: redPalm,
                angle: -0.12,
                reach: 3 * breath + 16 * g,
              ),
              _hand(
                asset: '$_dir/hand_yellow.png',
                width: 118,
                aspect: 596 / 720,
                pivot: const Offset(0.852, 0.242),
                flip: true,
                palm: yellowPalm,
                angle: 0.1,
                reach: 3 * math.sin(idle.value * 2 * math.pi * 3 + 1.4) + 16 * g,
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _hand({
    required String asset,
    required double width,
    required double aspect,
    required Offset pivot,
    required bool flip,
    required Offset palm,
    required double angle,
    required double reach,
  }) {
    final h = width * aspect;
    final px = flip ? 1 - pivot.dx : pivot.dx;
    final py = pivot.dy;
    Widget img = Image.asset(asset, width: width, height: h, fit: BoxFit.fill, gaplessPlayback: true);
    if (flip) img = Transform.flip(flipX: true, child: img);
    return Positioned(
      left: palm.dx - px * width + (flip ? -reach : reach),
      top: palm.dy - py * h,
      width: width,
      height: h,
      child: Transform.rotate(
        angle: angle,
        alignment: Alignment(px * 2 - 1, py * 2 - 1),
        child: img,
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Bouton « Se connecter » mis en avant :
//  autocollant blanc, reflet qui passe, s'enfonce au toucher
// ─────────────────────────────────────────────

class _LoginButton extends StatefulWidget {
  final VoidCallback onTap;
  final bool animate;
  const _LoginButton({required this.onTap, required this.animate});

  @override
  State<_LoginButton> createState() => _LoginButtonState();
}

class _LoginButtonState extends State<_LoginButton> with SingleTickerProviderStateMixin {
  late final AnimationController _shine =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  bool _down = false;

  @override
  void initState() {
    super.initState();
    if (widget.animate) _shine.repeat();
  }

  @override
  void didUpdateWidget(_LoginButton old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_shine.isAnimating) _shine.repeat();
    if (!widget.animate && _shine.isAnimating) _shine.stop();
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    const h = 54.0;
    const depth = 5.0;
    return Semantics(
      button: true,
      label: 'Se connecter',
      child: GestureDetector(
        onTapDown: (_) => _set(true),
        onTapUp: (_) {
          _set(false);
          widget.onTap();
        },
        onTapCancel: () => _set(false),
        child: SizedBox(
          height: h + depth,
          width: double.infinity,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            margin: EdgeInsets.only(top: _down ? depth : 0, bottom: _down ? 0 : depth),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(h / 2),
              border: Border.all(color: TouchlyColors.ink, width: 2.5),
              boxShadow: [
                if (!_down) const BoxShadow(color: TouchlyColors.ink, offset: Offset(0, depth)),
                BoxShadow(color: Colors.white.withOpacity(0.18), blurRadius: 22),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(h / 2),
              child: LayoutBuilder(builder: (context, c) {
                return Stack(children: [
                  // Reflet qui traverse le bouton de temps en temps
                  AnimatedBuilder(
                    animation: _shine,
                    builder: (context, _) {
                      final p = (_shine.value / 0.35).clamp(0.0, 1.0); // visible 35 % du cycle
                      return Positioned(
                        left: -60 + (c.maxWidth + 120) * Curves.easeInOut.transform(p),
                        top: -12,
                        bottom: -12,
                        width: 34,
                        child: Transform.rotate(
                          angle: 0.35,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                TouchlyColors.brandYellow.withOpacity(0),
                                TouchlyColors.brandYellow.withOpacity(0.55),
                                TouchlyColors.brandYellow.withOpacity(0),
                              ]),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Center(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: TouchlyColors.brandYellow,
                          border: Border.all(color: TouchlyColors.ink, width: 2),
                        ),
                        child: const Icon(Icons.person_rounded, size: 19, color: TouchlyColors.ink),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'SE CONNECTER',
                        style: TextStyle(
                          fontFamily: TouchlyFonts.display,
                          color: TouchlyColors.ink,
                          fontSize: 19,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded, size: 20, color: TouchlyColors.ink),
                    ]),
                  ),
                ]);
              }),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Petits éléments
// ─────────────────────────────────────────────

class _CornerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _CornerButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: TouchlyColors.ink.withOpacity(0.35),
              border: Border.all(color: Colors.white.withOpacity(0.3), width: 1.5),
            ),
            child: Icon(icon, size: 21, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _CarouselSkeleton extends StatelessWidget {
  const _CarouselSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Center(
      child: Container(
        width: math.min(w * 0.62, 420),
        margin: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          color: TouchlyColors.brandNavy.withOpacity(0.6),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withOpacity(0.15), width: 3),
        ),
        child: const Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3, color: TouchlyColors.brandYellow),
          ),
        ),
      ),
    );
  }
}

class _GhostPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _GhostPill({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: TouchlyColors.brandYellow,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: TouchlyColors.ink, width: 2),
          boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 3))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: TouchlyColors.ink),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              fontFamily: TouchlyFonts.display,
              color: TouchlyColors.ink,
              fontSize: 15,
            ),
          ),
        ]),
      ),
    );
  }
}

/// Trames de points (demi-teintes BD) dans les coins haut-gauche et bas-droit.
class _HalftonePainter extends CustomPainter {
  const _HalftonePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.06);
    const step = 14.0;
    final corners = [Offset.zero, Offset(size.width, size.height)];
    final reach = size.width * 0.6;
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        var k = 0.0;
        for (final c in corners) {
          k = math.max(k, 1 - (Offset(x, y) - c).distance / reach);
        }
        if (k <= 0) continue;
        canvas.drawCircle(Offset(x, y), 3.2 * k, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_HalftonePainter oldDelegate) => false;
}
