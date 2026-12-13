import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';

// ─────────────────────────────────────────────
//  Identité visuelle de chaque thème de démo
// ─────────────────────────────────────────────

enum ThemeKind { culture, sport, science, generic }

/// Tout ce qui sert à *afficher* un thème : titre court, accroche,
/// couleurs et icône. Le lien avec la base se fait par le nom du thème
/// (voir [ThemeVisual.fromName]) : aucune donnée métier n'est modifiée.
@immutable
class ThemeVisual {
  final ThemeKind kind;
  final String title;
  final String keywords;
  final String description;
  final Color accent;
  final Color accentDeep;
  /// Couleur du texte / des icônes posés sur l'accent (lisibilité).
  final Color onAccent;
  final IconData icon;
  final String? emoji;

  const ThemeVisual({
    required this.kind,
    required this.title,
    required this.keywords,
    required this.description,
    required this.accent,
    required this.accentDeep,
    required this.icon,
    this.onAccent = Colors.white,
    this.emoji,
  });

  static const culture = ThemeVisual(
    kind: ThemeKind.culture,
    title: 'Culture G',
    keywords: 'Histoire · Géo · Art · Actu',
    description: 'Explore tes connaissances et découvre ce que tu sais vraiment.',
    accent: TouchlyColors.brandYellow,
    accentDeep: TouchlyColors.brandYellowDeep,
    onAccent: TouchlyColors.ink,
    icon: Icons.public_rounded,
  );

  static const sport = ThemeVisual(
    kind: ThemeKind.sport,
    title: 'Sport',
    keywords: 'Foot · Basket · Tennis · Rugby · F1',
    description: 'Teste tes connaissances sur tes disciplines sportives préférées.',
    accent: TouchlyColors.brandRed,
    accentDeep: TouchlyColors.brandRedDeep,
    icon: Icons.emoji_events_rounded,
  );

  static const science = ThemeVisual(
    kind: ThemeKind.science,
    title: 'Science & Nature',
    keywords: 'Espace · Vivant · Physique · Planète',
    description: 'Explore les mystères de la science et du monde vivant.',
    accent: TouchlyColors.brandBlue,
    accentDeep: TouchlyColors.brandBlueDeep,
    icon: Icons.science_rounded,
  );

  /// Associe un thème Supabase (par son nom) à son identité visuelle.
  static ThemeVisual fromName(String name, {String? emoji}) {
    final n = name
        .toLowerCase()
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[àâä]'), 'a');
    if (n.contains('culture')) return culture;
    if (n.contains('sport')) return sport;
    if (n.contains('science') || n.contains('nature')) return science;
    return ThemeVisual(
      kind: ThemeKind.generic,
      title: name,
      keywords: '',
      description: 'Teste tes connaissances sur ce thème.',
      accent: TouchlyColors.brandYellow,
      accentDeep: TouchlyColors.brandYellowDeep,
      onAccent: TouchlyColors.ink,
      icon: Icons.quiz_rounded,
      emoji: emoji,
    );
  }
}

// ─────────────────────────────────────────────
//  Illustration composée (héros + satellites flottants)
// ─────────────────────────────────────────────

/// Composition vectorielle 100 % Flutter (aucun asset, aucun package),
/// style « autocollant » du logo : un élément central cerclé de blanc et
/// de marine, entouré de pastilles qui flottent quand la carte est active.
/// Couleurs limitées à la charte : jaune, rouge, bleu, marine, blanc.
class ThemeIllustration extends StatelessWidget {
  final ThemeVisual visual;
  final Animation<double> float; // 0 → 1 en boucle
  final bool animate;

  const ThemeIllustration({
    super.key,
    required this.visual,
    required this.float,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final s = math.min(c.maxWidth, c.maxHeight);
      if (s <= 0) return const SizedBox.shrink();

      final sats = _satellitesFor(visual);
      final heroBox = s * 0.70;

      return Center(
        child: SizedBox.square(
          dimension: s,
          child: AnimatedBuilder(
            animation: animate ? float : const AlwaysStoppedAnimation(0.0),
            // Couche statique (halo, orbite, étoiles) : construite une seule fois.
            child: RepaintBoundary(child: _StaticLayer(visual: visual, size: s)),
            builder: (context, staticLayer) {
              final t = animate ? float.value : 0.0;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: staticLayer!),
                  _placed(
                    s: s,
                    box: heroBox,
                    center: Offset(0, _wave(t, 0.1) * s * 0.012),
                    child: _Hero(visual: visual, box: heroBox),
                  ),
                  for (final sat in sats)
                    _placed(
                      s: s,
                      box: s * sat.size,
                      center: Offset(
                        math.cos(sat.angle * math.pi / 180) * s * sat.radius,
                        math.sin(sat.angle * math.pi / 180) * s * sat.radius +
                            _wave(t, sat.phase) * s * 0.022,
                      ),
                      child: Transform.rotate(
                        angle: sat.tilt + _wave(t, sat.phase + 0.3) * 0.05,
                        child: sat.builder(s * sat.size),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );
    });
  }

  static double _wave(double t, double phase) =>
      math.sin((t + phase) * 2 * math.pi);

  static Widget _placed({
    required double s,
    required double box,
    required Offset center,
    required Widget child,
  }) =>
      Positioned(
        left: s / 2 + center.dx - box / 2,
        top: s / 2 + center.dy - box / 2,
        width: box,
        height: box,
        child: child,
      );
}

// ── Définition des satellites par thème ──────

class _Sat {
  final double angle; // degrés, 0 = droite, 90 = bas
  final double radius = 0.37; // × taille de l'illustration
  final double size; // × taille de l'illustration
  final double tilt; // radians
  final double phase; // décalage de flottement
  final Widget Function(double size) builder;

  const _Sat(this.angle, this.builder,
      {this.size = 0.2, this.tilt = 0, this.phase = 0});
}

List<_Sat> _satellitesFor(ThemeVisual v) {
  const w = Colors.white;
  const y = TouchlyColors.brandYellow;
  const r = TouchlyColors.brandRed;
  switch (v.kind) {
    case ThemeKind.culture:
      return [
        _Sat(-145, (d) => _GlassBadge.icon(d, Icons.menu_book_rounded, w), tilt: -0.18, phase: 0.0),
        _Sat(-35, (d) => _GlassBadge.icon(d, Icons.account_balance_rounded, y), tilt: 0.12, phase: 0.25),
        _Sat(35, (d) => _GlassBadge.icon(d, Icons.lightbulb_rounded, y), tilt: -0.10, phase: 0.5),
        _Sat(145, (d) => _GlassBadge.icon(d, Icons.palette_rounded, r), tilt: 0.16, phase: 0.75),
      ];
    case ThemeKind.sport:
      return [
        _Sat(-160, (d) => _GlassBadge.icon(d, Icons.sports_soccer_rounded, w, circle: true),
            size: 0.19, tilt: -0.2, phase: 0.0),
        _Sat(-88, (d) => _GlassBadge.icon(d, Icons.sports_basketball_rounded, y, circle: true),
            size: 0.19, tilt: 0.15, phase: 0.2),
        _Sat(-15, (d) => _GlassBadge.icon(d, Icons.sports_tennis_rounded, w, circle: true),
            size: 0.19, tilt: 0.25, phase: 0.4),
        _Sat(55, (d) => _GlassBadge.icon(d, Icons.sports_rugby_rounded, y, circle: true),
            size: 0.19, tilt: -0.35, phase: 0.6),
        _Sat(125, (d) => _GlassBadge.icon(d, Icons.sports_motorsports_rounded, w, circle: true),
            size: 0.19, tilt: 0.1, phase: 0.8),
      ];
    case ThemeKind.science:
      return [
        _Sat(-140, (d) => _GlassBadge(size: d, tint: w,
            child: SizedBox(width: d * 0.42, height: d * 0.62,
                child: const CustomPaint(painter: _DnaPainter(w, y)))),
            size: 0.22, tilt: 0.35, phase: 0.0),
        _Sat(-60, (d) => _GlassBadge.icon(d, Icons.biotech_rounded, w), tilt: 0.12, phase: 0.3),
        _Sat(30, (d) => _GlassBadge.icon(d, Icons.eco_rounded, y), tilt: -0.15, phase: 0.55),
        _Sat(112, (d) => _GlassBadge.icon(d, Icons.auto_awesome_rounded, y), size: 0.18, tilt: 0.1, phase: 0.8),
      ];
    case ThemeKind.generic:
      return const [];
  }
}

// ── Élément central ───────────────────────────

class _Hero extends StatelessWidget {
  final ThemeVisual visual;
  final double box;
  const _Hero({required this.visual, required this.box});

  @override
  Widget build(BuildContext context) {
    final orb = box * 0.63;

    Widget? inner;
    switch (visual.kind) {
      case ThemeKind.culture:
        inner = Icon(Icons.public_rounded, size: orb * 0.62, color: visual.onAccent);
        break;
      case ThemeKind.sport:
        inner = Icon(Icons.emoji_events_rounded, size: orb * 0.56, color: visual.onAccent);
        break;
      case ThemeKind.science:
        inner = null; // la planète elle-même
        break;
      case ThemeKind.generic:
        inner = visual.emoji != null
            ? Text(visual.emoji!, style: TextStyle(fontSize: orb * 0.45))
            : Icon(visual.icon, size: orb * 0.55, color: visual.onAccent);
        break;
    }

    final orbWidget = _Orb(visual: visual, diameter: orb, child: inner);

    if (visual.kind != ThemeKind.science) return Center(child: orbWidget);

    // Planète avec anneau : arrière de l'anneau → planète → avant de l'anneau.
    return Stack(alignment: Alignment.center, children: [
      const Positioned.fill(child: CustomPaint(painter: _RingPainter(front: false, color: TouchlyColors.brandYellow))),
      orbWidget,
      const Positioned.fill(child: CustomPaint(painter: _RingPainter(front: true, color: TouchlyColors.brandYellow))),
    ]);
  }
}

class _Orb extends StatelessWidget {
  final ThemeVisual visual;
  final double diameter;
  final Widget? child;
  const _Orb({required this.visual, required this.diameter, this.child});

  @override
  Widget build(BuildContext context) {
    final ring = math.max(2.0, diameter * 0.035);
    return Container(
      width: diameter,
      height: diameter,
      padding: EdgeInsets.all(ring),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          // Ombre « tampon » franche, comme un autocollant posé sur la carte.
          BoxShadow(color: TouchlyColors.ink.withOpacity(0.85), offset: Offset(0, diameter * 0.06)),
          BoxShadow(color: visual.accentDeep.withOpacity(0.45), blurRadius: diameter * 0.45),
        ],
      ),
      child: Container(
        padding: EdgeInsets.all(ring),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: TouchlyColors.ink),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [visual.accent, visual.accentDeep],
            ),
          ),
          child: Stack(alignment: Alignment.center, children: [
            // Reflet brillant (comme les mains élastiques)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.45, -0.55),
                    radius: 0.8,
                    colors: [Colors.white.withOpacity(0.5), Colors.white.withOpacity(0)],
                  ),
                ),
              ),
            ),
            if (child != null) child!,
          ]),
        ),
      ),
    );
  }
}

// ── Badge en verre (satellites) ───────────────

class _GlassBadge extends StatelessWidget {
  final double size;
  final Color tint;
  final bool circle;
  final Widget child;

  const _GlassBadge({
    required this.size,
    required this.tint,
    required this.child,
    this.circle = false,
  });

  factory _GlassBadge.icon(double size, IconData icon, Color color, {bool circle = false}) =>
      _GlassBadge(
        size: size,
        tint: color,
        circle: circle,
        child: Icon(icon, size: size * 0.54, color: color),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size * 0.3),
        color: Color.lerp(TouchlyColors.ink, tint, 0.12),
        border: Border.all(color: tint.withOpacity(0.9), width: math.max(1.5, size * 0.05)),
        boxShadow: [
          BoxShadow(color: TouchlyColors.ink.withOpacity(0.8), offset: Offset(0, size * 0.09)),
        ],
      ),
      child: Center(child: child),
    );
  }
}

// ── Couche statique : halo, orbite, étincelles ─

class _StaticLayer extends StatelessWidget {
  final ThemeVisual visual;
  final double size;
  const _StaticLayer({required this.visual, required this.size});

  @override
  Widget build(BuildContext context) {
    final s = size;
    const sparkles = [
      Offset(-0.44, -0.05), Offset(0.42, 0.12), Offset(-0.12, -0.46),
      Offset(0.2, 0.45), Offset(0.46, -0.38), Offset(-0.38, 0.38),
    ];
    return Stack(clipBehavior: Clip.none, children: [
      // Halo coloré
      Center(
        child: Container(
          width: s * 0.95,
          height: s * 0.95,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              visual.accent.withOpacity(0.26),
              visual.accent.withOpacity(0.0),
            ]),
          ),
        ),
      ),
      // Orbite
      Positioned.fill(child: CustomPaint(painter: _OrbitPainter(radius: s * 0.37))),
      // Petites étincelles
      for (var i = 0; i < sparkles.length; i++)
        Positioned(
          left: s / 2 + sparkles[i].dx * s - 4,
          top: s / 2 + sparkles[i].dy * s - 4,
          child: Icon(
            Icons.star_rounded,
            size: i.isEven ? 9 : 6,
            color: i.isEven
                ? TouchlyColors.brandYellow.withOpacity(0.55)
                : Colors.white.withOpacity(0.3),
          ),
        ),
    ]);
  }
}

// ─────────────────────────────────────────────
//  Painters
// ─────────────────────────────────────────────

class _OrbitPainter extends CustomPainter {
  final double radius;
  const _OrbitPainter({required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withOpacity(0.10),
    );
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.radius != radius;
}

class _RingPainter extends CustomPainter {
  final bool front;
  final Color color;
  const _RingPainter({required this.front, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.38);
    final rect = Rect.fromCenter(
        center: Offset.zero, width: size.width * 0.92, height: size.width * 0.26);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.035
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(colors: [
        color.withOpacity(front ? 0.95 : 0.5),
        Colors.white.withOpacity(front ? 0.95 : 0.45),
        color.withOpacity(front ? 0.95 : 0.5),
      ]).createShader(rect);
    // Demi-anneau du haut derrière la planète, demi-anneau du bas devant.
    canvas.drawArc(rect, front ? 0 : math.pi, math.pi, false, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.front != front || old.color != color;
}

class _DnaPainter extends CustomPainter {
  final Color a;
  final Color b;
  const _DnaPainter(this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cx = w / 2, amp = w * 0.38;
    const steps = 36;
    final p1 = Path(), p2 = Path();
    final rung = Paint()
      ..color = Colors.white.withOpacity(0.55)
      ..strokeWidth = math.max(1.0, w * 0.07)
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i <= steps; i++) {
      final y = h * (i / steps);
      final ph = (i / steps) * math.pi * 2.5;
      final x1 = cx + math.sin(ph) * amp;
      final x2 = cx - math.sin(ph) * amp;
      if (i == 0) {
        p1.moveTo(x1, y);
        p2.moveTo(x2, y);
      } else {
        p1.lineTo(x1, y);
        p2.lineTo(x2, y);
      }
      if (i % 4 == 2) canvas.drawLine(Offset(x1, y), Offset(x2, y), rung);
    }

    final strand = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, w * 0.12)
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(p1, strand..color = a);
    canvas.drawPath(p2, strand..color = b);
  }

  @override
  bool shouldRepaint(_DnaPainter old) => old.a != a || old.b != b;
}

// ─────────────────────────────────────────────
//  Mini icône (miniatures de navigation)
// ─────────────────────────────────────────────

class ThemeMiniIcon extends StatelessWidget {
  final ThemeVisual visual;
  final double size;
  const ThemeMiniIcon({super.key, required this.visual, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: visual.accent,
        border: Border.all(color: TouchlyColors.ink, width: 2),
        boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
      ),
      child: Icon(visual.icon, size: size * 0.52, color: visual.onAccent),
    );
  }
}
