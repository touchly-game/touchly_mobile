import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/features/onboarding/widgets/theme_illustrations.dart';

const _textSub = Color(0xFFB3C8F0);

/// Carrousel infini de thèmes, façon « éventail de cartes » :
/// - carte active au centre, plus petite qu'avant pour laisser voir
///   les thèmes précédent et suivant, inclinés sur les côtés ;
/// - swipe, tap sur une carte voisine ou sur les flèches ;
/// - indicateur de position + indice « fais glisser ».
///
/// Le widget ne connaît que des [ThemeVisual] : la page reste maîtresse
/// des données et de la logique de lancement ([onStart] renvoie l'index réel).
class InfiniteThemeCarousel extends StatefulWidget {
  final List<ThemeVisual> visuals;
  final int initialIndex;
  final ValueChanged<int> onIndexChanged;
  final ValueChanged<int> onStart;

  const InfiniteThemeCarousel({
    super.key,
    required this.visuals,
    required this.onIndexChanged,
    required this.onStart,
    this.initialIndex = 0,
  });

  @override
  State<InfiniteThemeCarousel> createState() => _InfiniteThemeCarouselState();
}

class _InfiniteThemeCarouselState extends State<InfiniteThemeCarousel>
    with SingleTickerProviderStateMixin {
  /// Page de départ très loin dans les deux sens → boucle "infinie".
  static const _loopBase = 10000;

  PageController? _ctrl;
  late int _page;
  late final AnimationController _float;
  bool _interacted = false;
  bool _reduceMotion = false;

  int get _n => widget.visuals.length;
  int _real(int page) => ((page % _n) + _n) % _n;
  int get _current => _real(_page);

  @override
  void initState() {
    super.initState();
    _page = _n * _loopBase + widget.initialIndex.clamp(0, math.max(0, _n - 1));
    _float = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mq = MediaQuery.of(context);

    _reduceMotion = mq.disableAnimations;
    if (_reduceMotion) {
      _float.stop();
    } else if (!_float.isAnimating) {
      _float.repeat();
    }

    if (_ctrl == null) {
      final w = mq.size.width;
      // Carte plus étroite : les voisines dépassent nettement des deux côtés.
      final fraction = w >= 600 ? 0.46 : (w < 360 ? 0.72 : 0.66);
      _ctrl = PageController(initialPage: _page, viewportFraction: fraction);
      if (!_reduceMotion && _n > 1) _peekHint();
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    _float.dispose();
    super.dispose();
  }

  /// Petit "aperçu" automatique : la carte glisse légèrement puis revient,
  /// pour montrer qu'on peut swiper. Annulé si l'utilisateur a déjà touché.
  Future<void> _peekHint() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    final c = _ctrl;
    if (!mounted || _interacted || c == null || !c.hasClients) return;
    final start = c.offset;
    final dx = c.position.viewportDimension * 0.08;
    await c.animateTo(start + dx, duration: const Duration(milliseconds: 380), curve: Curves.easeOut);
    if (!mounted || _interacted || !c.hasClients) return;
    await c.animateTo(start, duration: const Duration(milliseconds: 700), curve: Curves.elasticOut);
  }

  void _goToPage(int page) {
    final c = _ctrl;
    if (c == null || !c.hasClients) return;
    _markInteracted();
    c.animateToPage(page, duration: const Duration(milliseconds: 460), curve: Curves.easeOutCubic);
  }

  void _markInteracted() {
    if (!_interacted) setState(() => _interacted = true);
  }

  void _onPageChanged(int page) {
    HapticFeedback.selectionClick();
    setState(() => _page = page);
    widget.onIndexChanged(_current);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl!;
    if (_n == 0) return const SizedBox.shrink();
    final current = widget.visuals[_current];

    return Column(
      children: [
        // ── Carrousel ─────────────────────────
        Expanded(
          child: NotificationListener<ScrollStartNotification>(
            onNotification: (n) {
              if (n.dragDetails != null) _markInteracted();
              return false;
            },
            child: PageView.builder(
              controller: ctrl,
              onPageChanged: _onPageChanged,
              physics: _n > 1
                  ? const BouncingScrollPhysics(parent: PageScrollPhysics())
                  : const NeverScrollableScrollPhysics(),
              clipBehavior: Clip.none,
              itemCount: _n > 1 ? null : 1, // null = infini
              itemBuilder: (context, i) {
                final real = _real(i);
                final isActive = i == _page;
                return LayoutBuilder(builder: (context, c) {
                  // Format carte à jouer : jamais plus haute que 1,5 × sa largeur.
                  final h = math.min(c.maxHeight, c.maxWidth * 1.5);
                  return Center(
                    child: SizedBox(
                      height: h,
                      child: _FanTransform(
                        controller: ctrl,
                        index: i,
                        fallbackPage: _page,
                        child: RepaintBoundary(
                          child: ThemeCard(
                            visual: widget.visuals[real],
                            isActive: isActive,
                            float: _float,
                            animate: !_reduceMotion,
                            onTap: () => _goToPage(i),
                            onStart: () => widget.onStart(real),
                          ),
                        ),
                      ),
                    ),
                  );
                });
              },
            ),
          ),
        ),

        if (_n > 1) ...[
          const SizedBox(height: 8),
          // ── Flèches + position ──────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ArrowButton(
                icon: Icons.chevron_left_rounded,
                label: 'Thème précédent : ${widget.visuals[_real(_page - 1)].title}',
                onTap: () => _goToPage(_page - 1),
              ),
              const SizedBox(width: 14),
              _LoopDots(controller: ctrl, visuals: widget.visuals, fallbackPage: _page),
              const SizedBox(width: 14),
              _ArrowButton(
                icon: Icons.chevron_right_rounded,
                label: 'Thème suivant : ${widget.visuals[_real(_page + 1)].title}',
                onTap: () => _goToPage(_page + 1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // ── Indice de swipe (disparaît après la 1re interaction) ──
          AnimatedOpacity(
            duration: const Duration(milliseconds: 400),
            opacity: _interacted ? 0 : 1,
            child: _SwipeHint(float: _float, animate: !_reduceMotion, color: current.accent),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Effet « éventail » : les voisines rapetissent,
//  s'inclinent et se rapprochent du centre
// ─────────────────────────────────────────────

class _FanTransform extends StatelessWidget {
  final PageController controller;
  final int index;
  final int fallbackPage;
  final Widget child;

  const _FanTransform({
    required this.controller,
    required this.index,
    required this.fallbackPage,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) {
        double page = fallbackPage.toDouble();
        if (controller.hasClients && controller.position.haveDimensions) {
          page = controller.page ?? page;
        }
        final delta = (index - page).clamp(-1.5, 1.5);
        final side = delta.clamp(-1.0, 1.0);
        final d = side.abs();

        final scale = 1 - 0.14 * d;
        final opacity = 1 - 0.3 * d;
        final dy = 16.0 * d;
        final dx = -side * 10.0; // vers le centre : on en voit davantage
        final angle = side * 0.11; // ≈ 6°, comme des cartes tenues en main

        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.rotate(
              angle: angle,
              alignment: Alignment.bottomCenter,
              child: Transform.scale(scale: scale, child: child),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
//  Carte de thème (style autocollant du logo)
// ─────────────────────────────────────────────

class ThemeCard extends StatelessWidget {
  final ThemeVisual visual;
  final bool isActive;
  final Animation<double> float;
  final bool animate;
  final VoidCallback onTap;
  final VoidCallback onStart;

  const ThemeCard({
    super.key,
    required this.visual,
    required this.isActive,
    required this.float,
    required this.animate,
    required this.onTap,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final v = visual;
    const radius = 28.0;
    return Semantics(
      label: isActive ? 'Thème ${v.title}' : 'Afficher le thème ${v.title}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: isActive ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.fromLTRB(6, 6, 6, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: Colors.white, // liseré blanc extérieur, comme le logo
            boxShadow: [
              // Ombre franche à la couleur du thème : même de côté,
              // on reconnaît le thème précédent / suivant.
              BoxShadow(color: v.accentDeep.withOpacity(0.95), offset: const Offset(0, 7)),
              if (isActive)
                BoxShadow(color: v.accent.withOpacity(0.35), blurRadius: 36, spreadRadius: -4),
            ],
          ),
          padding: const EdgeInsets.all(3),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius - 3),
              border: Border.all(color: TouchlyColors.ink, width: 3),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(TouchlyColors.brandNavy, v.accent, 0.22)!,
                  TouchlyColors.brandNavy,
                  Color.lerp(TouchlyColors.brandNavy, TouchlyColors.night, 0.5)!,
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius - 6),
              child: Stack(children: [
                // Trame de points façon BD, dans le coin haut
                const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _CardDotsPainter()))),
                LayoutBuilder(builder: (context, c) {
                  final h = c.maxHeight;
                  final compact = h < 300;
                  final tiny = h < 250;
                  final pad = compact ? 12.0 : 16.0;

                  return Padding(
                    padding: EdgeInsets.fromLTRB(pad, pad, pad, pad + 2),
                    child: Column(
                      children: [
                        Expanded(
                          child: ThemeIllustration(
                            visual: v,
                            float: float,
                            animate: animate && isActive,
                          ),
                        ),
                        // Titre en Luckiest Guy (majuscules) : rétrécit s'il est trop long.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            v.title,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: TouchlyFonts.display,
                              color: Colors.white,
                              fontSize: compact ? 20 : 23,
                              height: 1.1,
                              shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))],
                            ),
                          ),
                        ),
                        if (v.keywords.isNotEmpty && !tiny) ...[
                          const SizedBox(height: 4),
                          Text(
                            v.keywords.toUpperCase(),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color.lerp(v.accent, Colors.white, 0.3),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                        if (!compact) ...[
                          const SizedBox(height: 6),
                          Text(
                            v.description,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _textSub,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              height: 1.3,
                            ),
                          ),
                        ],
                        SizedBox(height: compact ? 10 : 14),
                        IgnorePointer(
                          ignoring: !isActive,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 300),
                            opacity: isActive ? 1 : 0.4,
                            child: StartTestButton(
                              visual: v,
                              height: compact ? 44 : 50,
                              onTap: onStart,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Trame de points (demi-teintes BD) qui s'estompe depuis le coin haut droit.
class _CardDotsPainter extends CustomPainter {
  const _CardDotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.07);
    const step = 11.0;
    final origin = Offset(size.width, 0);
    final reach = size.width * 0.75;
    for (var y = step / 2; y < size.height * 0.6; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        final k = 1 - (Offset(x, y) - origin).distance / reach;
        if (k <= 0) continue;
        canvas.drawCircle(Offset(x, y), 2.6 * k, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_CardDotsPainter oldDelegate) => false;
}

// ─────────────────────────────────────────────
//  Bouton "Commencer le test" (autocollant qui s'enfonce)
// ─────────────────────────────────────────────

class StartTestButton extends StatefulWidget {
  final ThemeVisual visual;
  final double height;
  final VoidCallback onTap;

  const StartTestButton({
    super.key,
    required this.visual,
    required this.onTap,
    this.height = 50,
  });

  @override
  State<StartTestButton> createState() => _StartTestButtonState();
}

class _StartTestButtonState extends State<StartTestButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.visual;
    final h = widget.height;
    const depth = 4.0;
    return Semantics(
      button: true,
      label: 'Commencer le test ${v.title}',
      child: GestureDetector(
        onTapDown: (_) => _set(true),
        onTapUp: (_) {
          _set(false);
          widget.onTap();
        },
        onTapCancel: () => _set(false),
        child: SizedBox(
          height: h + depth,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            margin: EdgeInsets.only(top: _down ? depth : 0, bottom: _down ? 0 : depth),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(h / 2),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(v.accent, Colors.white, 0.15)!, v.accent],
              ),
              border: Border.all(color: TouchlyColors.ink, width: 2.5),
              boxShadow: [
                if (!_down) const BoxShadow(color: TouchlyColors.ink, offset: Offset(0, depth)),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Commencer le test',
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: TouchlyFonts.display,
                        color: v.onAccent,
                        fontSize: 15.5,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: v.onAccent.withOpacity(0.16),
                  ),
                  child: Icon(Icons.play_arrow_rounded, size: 17, color: v.onAccent),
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
//  Flèches précédent / suivant
// ─────────────────────────────────────────────

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ArrowButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withOpacity(0.08),
            border: Border.all(color: Colors.white.withOpacity(0.18), width: 1.5),
          ),
          child: Icon(icon, size: 24, color: Colors.white),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Indicateur de position (suit le doigt, circulaire,
//  chaque point prend la couleur de son thème)
// ─────────────────────────────────────────────

class _LoopDots extends StatelessWidget {
  final PageController controller;
  final List<ThemeVisual> visuals;
  final int fallbackPage;

  const _LoopDots({required this.controller, required this.visuals, required this.fallbackPage});

  @override
  Widget build(BuildContext context) {
    final count = visuals.length;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        double page = fallbackPage.toDouble();
        if (controller.hasClients && controller.position.haveDimensions) {
          page = controller.page ?? page;
        }
        final f = page % count;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(count, (i) {
            final raw = (f - i).abs();
            final d = math.min(raw, count - raw).clamp(0.0, 1.0);
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: 8 + (1 - d) * 16,
              height: 8,
              decoration: BoxDecoration(
                color: Color.lerp(visuals[i].accent, Colors.white.withOpacity(0.25), d),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
//  Indice "fais glisser"
// ─────────────────────────────────────────────

class _SwipeHint extends StatelessWidget {
  final Animation<double> float;
  final bool animate;
  final Color color;
  const _SwipeHint({required this.float, required this.animate, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedBuilder(
          animation: animate ? float : const AlwaysStoppedAnimation(0.0),
          builder: (context, child) => Transform.translate(
            offset: Offset(math.sin(float.value * 2 * math.pi * 4) * 4, 0),
            child: child,
          ),
          child: Icon(Icons.swipe_rounded, size: 15, color: color),
        ),
        const SizedBox(width: 8),
        Text(
          'Fais glisser pour changer de thème',
          style: TextStyle(
            color: _textSub.withOpacity(0.85),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
