import 'dart:math' as math;

import 'package:flutter/material.dart';

// ─────────────────────────────────────────────
//  Mains élastiques Touchly — scène illustrée
//  4 mains (jaune, rouge, vert, bleu) qui viennent "attraper"
//  une carte au centre, comme pendant une vraie partie.
//
//  Assets requis (pubspec.yaml) :
//    - lib/assets/images/hands/
// ─────────────────────────────────────────────

const _handsDir = 'lib/assets/images/hands';

/// Taille de référence de la scène : tout est mis à l'échelle à partir d'ici.
const _designW = 340.0;
const _designH = 150.0;
const _cardCenter = Offset(_designW / 2, _designH / 2 + 4);

@immutable
class _HandSpec {
  final String color;
  final double width; // largeur de l'image (bras compris) en px design
  final double aspect; // hauteur / largeur de l'image
  final bool flip; // miroir horizontal (main venant de la droite)
  final double angleDeg; // rotation autour de la paume (sens horaire)
  final Offset pivot; // centre de la paume dans l'image NON retournée (0..1)
  final Offset target; // où poser la paume, en px design
  final double phase; // décalage du mouvement de "va-et-vient"

  const _HandSpec({
    required this.color,
    required this.width,
    required this.aspect,
    required this.flip,
    required this.angleDeg,
    required this.pivot,
    required this.target,
    required this.phase,
  });
}

const _hands = <_HandSpec>[
  _HandSpec(
    color: 'red', width: 190, aspect: 333 / 720, flip: false, angleDeg: 10,
    pivot: Offset(0.855, 0.366),
    target: Offset(_designW / 2 - 46, _designH / 2 + 4 - 16), phase: 0.0,
  ),
  _HandSpec(
    color: 'yellow', width: 150, aspect: 596 / 720, flip: true, angleDeg: -8,
    pivot: Offset(0.852, 0.242),
    target: Offset(_designW / 2 + 46, _designH / 2 + 4 - 20), phase: 0.25,
  ),
  _HandSpec(
    color: 'blue', width: 190, aspect: 311 / 720, flip: false, angleDeg: -38,
    pivot: Offset(0.853, 0.405),
    target: Offset(_designW / 2 - 36, _designH / 2 + 4 + 40), phase: 0.5,
  ),
  _HandSpec(
    color: 'green', width: 190, aspect: 311 / 720, flip: true, angleDeg: 38,
    pivot: Offset(0.853, 0.405),
    target: Offset(_designW / 2 + 38, _designH / 2 + 4 + 40), phase: 0.75,
  ),
];

/// Scène des mains. [grab] = true → les mains "claquent" sur la carte
/// (utilisé quand on appuie sur le bouton d'action à côté).
class StickyHandsScene extends StatefulWidget {
  final bool grab;
  const StickyHandsScene({super.key, this.grab = false});

  @override
  State<StickyHandsScene> createState() => _StickyHandsSceneState();
}

class _StickyHandsSceneState extends State<StickyHandsScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _idle;

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _idle.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final k = (c.maxWidth / _designW).clamp(0.8, 1.35);
      final sceneW = _designW * k;
      final dx = (c.maxWidth - sceneW) / 2;

      return SizedBox(
        height: _designH * k,
        child: ClipRect(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.grab ? 1.0 : 0.0),
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            builder: (context, grab, _) => AnimatedBuilder(
              animation: _idle,
              builder: (context, _) {
                return Stack(clipBehavior: Clip.none, children: [
                  // Halo jaune derrière la carte
                  Positioned(
                    left: dx + (_cardCenter.dx - 90) * k,
                    top: (_cardCenter.dy - 90) * k,
                    width: 180 * k,
                    height: 180 * k,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [
                          const Color(0xFFFFD700).withOpacity(0.22 + 0.12 * grab),
                          const Color(0xFFFFD700).withOpacity(0),
                        ]),
                      ),
                    ),
                  ),
                  // Carte au centre
                  Positioned(
                    left: dx + (_cardCenter.dx - 32) * k,
                    top: (_cardCenter.dy - 44) * k,
                    width: 64 * k,
                    height: 88 * k,
                    child: Transform.rotate(
                      angle: -6 * math.pi / 180,
                      child: Transform.scale(
                        scale: 1 - 0.04 * grab,
                        child: _MiniQuestionCard(scale: k),
                      ),
                    ),
                  ),
                  for (final h in _hands) _buildHand(h, k, dx, grab),
                ]);
              },
            ),
          ),
        ),
      );
    });
  }

  Widget _buildHand(_HandSpec h, double k, double dx, double grab) {
    final w = h.width * k;
    final hgt = w * h.aspect;
    final px = h.flip ? 1 - h.pivot.dx : h.pivot.dx;
    final py = h.pivot.dy;

    // Direction paume → carte : va-et-vient léger + "claque" au tap.
    final dir = _cardCenter - h.target;
    final len = dir.distance == 0 ? 1.0 : dir.distance;
    final unit = Offset(dir.dx / len, dir.dy / len);
    final wave = math.sin((_idle.value + h.phase) * 2 * math.pi);
    final reach = (3.0 * wave + 9.0 * grab) * k;

    return Positioned(
      left: dx + h.target.dx * k - px * w + unit.dx * reach,
      top: h.target.dy * k - py * hgt + unit.dy * reach,
      width: w,
      height: hgt,
      child: Transform.rotate(
        angle: (h.angleDeg + wave * 1.5) * math.pi / 180,
        alignment: Alignment(px * 2 - 1, py * 2 - 1),
        child: Transform.flip(
          flipX: h.flip,
          child: Image.asset(
            '$_handsDir/hand_${h.color}.png',
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _MiniQuestionCard extends StatelessWidget {
  final double scale;
  const _MiniQuestionCard({required this.scale});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10 * scale),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 14 * scale,
            offset: Offset(0, 6 * scale),
          ),
        ],
      ),
      padding: EdgeInsets.all(4 * scale),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7 * scale),
          border: Border.all(color: const Color(0xFFFFD700), width: 2 * scale),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '?',
              style: TextStyle(
                color: const Color(0xFF0A1A4E),
                fontSize: 30 * scale,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
            SizedBox(height: 4 * scale),
            Text(
              'TOUCHLY',
              style: TextStyle(
                color: const Color(0xFF1A5AE8),
                fontSize: 6.5 * scale,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2 * scale,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
