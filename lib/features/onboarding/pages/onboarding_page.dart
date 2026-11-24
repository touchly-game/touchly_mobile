import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/features/onboarding/widgets/theme_carousel.dart';
import 'package:touchly/features/onboarding/widgets/theme_illustrations.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/features/demo/pages/demo_game_page.dart';
import 'package:touchly/features/auth/pages/login_page.dart';
import 'package:touchly/features/auth/pages/register_page.dart';
import 'package:touchly/features/settings/pages/rules_settings_page.dart';

// ─────────────────────────────────────────────
//  Design tokens Touchly
// ─────────────────────────────────────────────
const _bgBottom    = Color(0xFF060E30);
const _bgMid       = Color(0xFF0A2A6E);
const _bgTop       = Color(0xFF1A5AE8);
const _yellow      = Color(0xFFFFD700);
const _textPrimary = Color(0xFFFFFFFF);
const _textSub     = Color(0xFFB3C8F0);
// ─────────────────────────────────────────────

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

class _OnboardingPageState extends State<OnboardingPage>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final Animation<double>   _pulseAnim;

  // ── Thèmes de démo ─────────────────────────
  List<AppTheme> _themes        = [];
  bool           _loadingThemes = true;
  String?        _themesError;
  int            _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    _loadThemes();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadThemes() async {
    setState(() { _loadingThemes = true; _themesError = null; });
    try {
      final data = await Supabase.instance.client
          .from('themes')
          .select('*')
          .inFilter('name', _demoThemeNames)
          .eq('is_active', true) as List;

      final fetched = data
          .map((e) => AppTheme.fromMap(e as Map<String, dynamic>))
          .toList();

      // Réordonne selon _demoThemeNames pour un affichage prévisible.
      fetched.sort((a, b) => _demoThemeNames
          .indexOf(a.name)
          .compareTo(_demoThemeNames.indexOf(b.name)));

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
          _themesError = 'Impossible de charger les thèmes.';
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

  ThemeVisual _visualOf(AppTheme t) => ThemeVisual.fromName(t.name, emoji: t.emoji);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final accent = _themes.isEmpty
        ? const Color(0xFF2979FF)
        : _visualOf(_themes[_selectedIndex.clamp(0, _themes.length - 1)]).accentDeep;
    final logoHeight = (size.height * 0.11).clamp(60.0, 120.0);

    return Scaffold(
      backgroundColor: _bgBottom,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgMid, _bgBottom],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -80, left: -80,
              child: _GlowBlob(size: 300, color: _yellow.withOpacity(0.06)),
            ),
            // Halo d'ambiance qui prend la couleur du thème actif
            Positioned(
              left: -size.width * 0.25,
              right: -size.width * 0.25,
              top: size.height * 0.28,
              height: size.width * 1.5,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      accent.withOpacity(0.28),
                      accent.withOpacity(0.0),
                    ]),
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  // ── EN-TÊTE : logo compact ─────
                  const SizedBox(height: 8),
                  ScaleTransition(
                    scale: _pulseAnim,
                    child: Image.asset(
                      'lib/assets/images/logo_touchly.png',
                      height: logoHeight,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'LE JEU DES GRANDES SOIRÉES',
                    style: TextStyle(
                      color: _textPrimary.withOpacity(0.75),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.4,
                    ),
                  ),

                  // ── TITRE ──────────────────────
                  const SizedBox(height: 16),
                  const Text(
                    'Choisis ton thème',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'et lance un test en quelques secondes',
                    style: TextStyle(
                      color: _textSub,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),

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

                  // ── PIED DE PAGE ───────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
                    child: Column(
                      children: [
                        _GhostPill(
                          icon: Icons.tune_rounded,
                          label: 'Règles & paramètres',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const RulesSettingsPage()),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Déjà un compte ? ',
                              style: TextStyle(color: _textSub, fontSize: 13.5),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const LoginPage()),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(vertical: 6),
                                child: Text(
                                  'Se connecter',
                                  style: TextStyle(
                                    color: _yellow,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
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
      onIndexChanged: (i) => setState(() => _selectedIndex = i),
      onStart: (i) {
        _selectedIndex = i;
        _startDemo();
      },
    );
  }
}

// ─────────────────────────────────────────────
//  Squelette de chargement
// ─────────────────────────────────────────────
class _CarouselSkeleton extends StatelessWidget {
  const _CarouselSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Center(
      child: Container(
        width: w * 0.72,
        margin: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
        ),
        child: const Center(
          child: SizedBox(
            width: 28, height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: _yellow),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Bouton secondaire discret
// ─────────────────────────────────────────────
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
          color: Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withOpacity(0.14)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 17, color: _textPrimary.withOpacity(0.85)),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Utilitaire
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