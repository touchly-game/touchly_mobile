import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:touchly/features/onboarding/widgets/theme_illustrations.dart';

const _textPrimary = Color(0xFFFFFFFF);
const _textSub = Color(0xFFB3C8F0);

/// Carrousel infini de thèmes :
/// - carte active au centre, voisines visibles avec effet de profondeur 3D ;
/// - swipe, tap sur une carte voisine, ou tap sur les miniatures préc./suiv. ;
/// - indicateur de position circulaire + indice "fais glisser".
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
      final fraction = w >= 600 ? 0.52 : (w < 360 ? 0.84 : 0.78);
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
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    final c = _ctrl;
    if (!mounted || _interacted || c == null || !c.hasClients) return;
    final start = c.offset;
    final dx = c.position.viewportDimension * 0.07;
    await c.animateTo(start + dx,
        duration: const Duration(milliseconds: 380), curve: Curves.easeOut);
    if (!mounted || _interacted || !c.hasClients) return;
    await c.animateTo(start,
        duration: const Duration(milliseconds: 650), curve: Curves.elasticOut);
  }

  void _goToPage(int page) {
    final c = _ctrl;
    if (c == null || !c.hasClients) return;
    _markInteracted();
    c.animateToPage(page,
        duration: const Duration(milliseconds: 460), curve: Curves.easeOutCubic);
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

    final prev = widget.visuals[_real(_page - 1)];
    final next = widget.visuals[_real(_page + 1)];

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
                return _DepthTransform(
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
                );
              },
            ),
          ),
        ),

        if (_n > 1) ...[
          const SizedBox(height: 10),
          // ── Miniatures préc. / suiv. + position ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: _NavThumb(
                    visual: prev,
                    isNext: false,
                    onTap: () => _goToPage(_page - 1),
                  ),
                ),
                const SizedBox(width: 12),
                _LoopDots(controller: ctrl, count: _n, fallbackPage: _page),
                const SizedBox(width: 12),
                Expanded(
                  child: _NavThumb(
                    visual: next,
                    isNext: true,
                    onTap: () => _goToPage(_page + 1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // ── Indice de swipe (disparaît après la 1re interaction) ──
          AnimatedOpacity(
            duration: const Duration(milliseconds: 400),
            opacity: _interacted ? 0 : 1,
            child: _SwipeHint(float: _float, animate: !_reduceMotion),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Effet de profondeur (échelle, opacité, rotation 3D)
// ─────────────────────────────────────────────

class _DepthTransform extends StatelessWidget {
  final PageController controller;
  final int index;
  final int fallbackPage;
  final Widget child;

  const _DepthTransform({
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
        final d = delta.abs().clamp(0.0, 1.0);

        final scale = 1 - 0.13 * d;
        final opacity = 1 - 0.5 * d;
        final dy = 22.0 * d;
        final rotY = -delta.clamp(-1.0, 1.0) * 0.22;

        final perspective = Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateY(rotY);

        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform(
              alignment: Alignment.center,
              transform: perspective,
              child: Transform.scale(scale: scale, child: child),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
//  Carte de thème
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isActive ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(const Color(0xFF0E2A78), v.accentDeep, 0.32)!,
              const Color(0xFF0B1C55),
              const Color(0xFF081340),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
          border: Border.all(
            color: isActive ? v.accent.withOpacity(0.55) : Colors.white.withOpacity(0.08),
            width: isActive ? 1.4 : 1,
          ),
          boxShadow: [
            if (isActive)
              BoxShadow(
                color: v.accentDeep.withOpacity(0.42),
                blurRadius: 42,
                spreadRadius: -6,
                offset: const Offset(0, 18),
              ),
            BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: LayoutBuilder(builder: (context, c) {
            final h = c.maxHeight;
            final compact = h < 400;
            final tiny = h < 310;
            final pad = compact ? 16.0 : 20.0;

            return Padding(
              padding: EdgeInsets.all(pad),
              child: Column(
                children: [
                  _CardTopRow(visual: v, isActive: isActive, compact: compact),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: tiny ? 2 : 6),
                      child: ThemeIllustration(
                        visual: v,
                        float: float,
                        animate: animate && isActive,
                      ),
                    ),
                  ),
                  Text(
                    v.title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: compact ? 22 : 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                      height: 1.1,
                    ),
                  ),
                  if (v.keywords.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      v.keywords.toUpperCase(),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color.lerp(v.accent, Colors.white, 0.35),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                  if (!tiny) ...[
                    SizedBox(height: compact ? 6 : 8),
                    Text(
                      v.description,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _textSub,
                        fontSize: compact ? 12.5 : 13.5,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ],
                  SizedBox(height: compact ? 12 : 16),
                  IgnorePointer(
                    ignoring: !isActive,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: isActive ? 1 : 0.35,
                      child: StartTestButton(
                        visual: v,
                        height: compact ? 48 : 54,
                        onTap: onStart,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _CardTopRow extends StatelessWidget {
  final ThemeVisual visual;
  final bool isActive;
  final bool compact;
  const _CardTopRow({required this.visual, required this.isActive, required this.compact});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.bolt_rounded, size: 13, color: Color.lerp(visual.accent, Colors.white, 0.3)),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  'Gratuit · sans inscription',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _textPrimary.withOpacity(0.85),
                    fontSize: compact ? 10 : 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        // Indicateur "sélectionné"
        AnimatedScale(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutBack,
          scale: isActive ? 1 : 0.4,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: isActive ? 1 : 0,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [visual.accent, visual.accentDeep]),
                boxShadow: [
                  BoxShadow(color: visual.accentDeep.withOpacity(0.5), blurRadius: 10),
                ],
              ),
              child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Bouton "Commencer le test"
// ─────────────────────────────────────────────

class StartTestButton extends StatefulWidget {
  final ThemeVisual visual;
  final double height;
  final VoidCallback onTap;

  const StartTestButton({
    super.key,
    required this.visual,
    required this.onTap,
    this.height = 54,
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
        child: AnimatedScale(
          duration: const Duration(milliseconds: 110),
          scale: _down ? 0.96 : 1,
          child: Container(
            height: h,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(h * 0.38),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [v.accent, v.accentDeep],
              ),
              boxShadow: [
                BoxShadow(
                  color: v.accentDeep.withOpacity(_down ? 0.25 : 0.45),
                  blurRadius: _down ? 12 : 24,
                  offset: Offset(0, _down ? 4 : 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Commencer le test',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.2,
                    shadows: [Shadow(color: Color(0x33000000), blurRadius: 6)],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.22),
                  ),
                  child: const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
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
//  Miniatures précédent / suivant
// ─────────────────────────────────────────────

class _NavThumb extends StatelessWidget {
  final ThemeVisual visual;
  final bool isNext;
  final VoidCallback onTap;

  const _NavThumb({required this.visual, required this.isNext, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final label = Column(
      crossAxisAlignment: isNext ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isNext ? 'SUIVANT' : 'PRÉCÉDENT',
          style: TextStyle(
            color: _textSub.withOpacity(0.7),
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          visual.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: isNext ? TextAlign.right : TextAlign.left,
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );

    final chevron = Icon(
      isNext ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
      size: 18,
      color: _textSub,
    );

    final content = Row(
      key: ValueKey('${visual.title}-$isNext'),
      children: isNext
          ? [
              Expanded(child: label),
              const SizedBox(width: 8),
              ThemeMiniIcon(visual: visual, size: 30),
              const SizedBox(width: 2),
              chevron,
            ]
          : [
              chevron,
              const SizedBox(width: 2),
              ThemeMiniIcon(visual: visual, size: 30),
              const SizedBox(width: 8),
              Expanded(child: label),
            ],
    );

    return Semantics(
      button: true,
      label: '${isNext ? 'Thème suivant' : 'Thème précédent'} : ${visual.title}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.10)),
          ),
          child: ClipRect(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: Offset(isNext ? 0.25 : -0.25, 0),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Indicateur de position (suit le doigt, circulaire)
// ─────────────────────────────────────────────

class _LoopDots extends StatelessWidget {
  final PageController controller;
  final int count;
  final int fallbackPage;

  const _LoopDots({required this.controller, required this.count, required this.fallbackPage});

  @override
  Widget build(BuildContext context) {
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
              width: 6 + (1 - d) * 14,
              height: 6,
              decoration: BoxDecoration(
                color: Color.lerp(const Color(0xFFFFD700), Colors.white.withOpacity(0.25), d),
                borderRadius: BorderRadius.circular(3),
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
  const _SwipeHint({required this.float, required this.animate});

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
          child: Icon(Icons.swipe_rounded, size: 15, color: _textSub.withOpacity(0.8)),
        ),
        const SizedBox(width: 8),
        Text(
          'Fais glisser pour découvrir les thèmes',
          style: TextStyle(
            color: _textSub.withOpacity(0.8),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
