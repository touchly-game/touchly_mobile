import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

/// Mode Apéro : annonce animée "🍻 X distribue une gorgée !".
/// Reste affichée le temps de profiter du moment : on ne passe à la
/// question suivante qu'en appuyant sur « Continuer » (pas de fermeture
/// automatique, ni en touchant à côté).
Future<void> showAperoOverlay(BuildContext context, {required String winnerName}) {
  HapticFeedback.mediumImpact();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withOpacity(0.72),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, __, ___) => _AperoOverlay(winnerName: winnerName),
    transitionBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
  );
}

class _AperoOverlay extends StatefulWidget {
  final String winnerName;
  const _AperoOverlay({required this.winnerName});

  @override
  State<_AperoOverlay> createState() => _AperoOverlayState();
}

class _AperoOverlayState extends State<_AperoOverlay> with TickerProviderStateMixin {
  late final AnimationController _clink;
  late final AnimationController _bubbles;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _clink = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
    _bubbles = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    HapticFeedback.selectionClick();
    // Ne ferme que si l'annonce est encore au premier plan
    // (évite de fermer l'écran de jeu si elle a déjà été fermée).
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _clink.dispose();
    _bubbles.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Le bouton retour ferme aussi l'annonce (comme « Continuer »).
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Material(
        color: Colors.transparent,
        child: Stack(children: [
          // Bulles qui montent
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _bubbles,
              builder: (context, _) => CustomPaint(painter: _BubblesPainter(_bubbles.value)),
            ),
          ),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Les deux verres qui trinquent
              SizedBox(
                height: 150,
                width: 260,
                child: AnimatedBuilder(
                  animation: _clink,
                  builder: (context, _) {
                    final t = Curves.easeOutBack.transform(_clink.value.clamp(0.0, 0.55) / 0.55);
                    final shake = _clink.value > 0.5
                        ? math.sin((_clink.value - 0.5) * 18 * math.pi) * (1 - _clink.value) * 0.18
                        : 0.0;
                    final dx = (1 - t) * 90;
                    return Stack(alignment: Alignment.center, children: [
                      Transform.translate(
                        offset: Offset(-34 - dx, 0),
                        child: Transform.rotate(angle: 0.32 * t + shake, child: const _Glass()),
                      ),
                      Transform.translate(
                        offset: Offset(34 + dx, 0),
                        child: Transform.rotate(
                          angle: -0.32 * t - shake,
                          child: Transform.flip(flipX: true, child: const _Glass()),
                        ),
                      ),
                      if (_clink.value > 0.5)
                        Positioned(
                          top: 6,
                          child: Opacity(
                            opacity: (1 - (_clink.value - 0.5) * 2).clamp(0.0, 1.0),
                            child: const Text('✨', style: TextStyle(fontSize: 34)),
                          ),
                        ),
                    ]);
                  },
                ),
              ),
              const SizedBox(height: 18),
              ScaleTransition(
                scale: CurvedAnimation(parent: _clink, curve: const Interval(0.35, 1, curve: Curves.elasticOut)),
                child: Column(children: [
                  const StickerBadge(label: '🍻  MODE APÉRO', fontSize: 14, angle: -0.04),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: StrokeText(
                      widget.winnerName,
                      maxLines: 2,
                      strokeColor: TouchlyColors.ink,
                      strokeWidth: 8,
                      style: const TextStyle(fontFamily: TouchlyFonts.card,
                          color: TouchlyColors.yellow, fontSize: 36,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text('distribue une gorgée !',
                      style: TextStyle(fontFamily: TouchlyFonts.card,
                          color: TouchlyColors.white, fontSize: 23, fontWeight: FontWeight.w800,
                          shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 3))])),
                  const SizedBox(height: 6),
                  Text('à la personne de son choix',
                      style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.9), fontSize: 14)),
                ]),
              ),
              const SizedBox(height: 36),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: StickerButton(
                  label: 'Continuer',
                  icon: Icons.arrow_forward_rounded,
                  onTap: _close,
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Verre de bière stylisé (dessiné, pas d'asset).
class _Glass extends StatelessWidget {
  const _Glass();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      height: 104,
      child: CustomPaint(painter: _GlassPainter()),
    );
  }
}

class _GlassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.08, h * 0.18, w * 0.62, h * 0.78),
      bottomLeft: const Radius.circular(10),
      bottomRight: const Radius.circular(10),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
    );
    // Anse
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.62, h * 0.36, w * 0.32, h * 0.38), const Radius.circular(14)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..color = Colors.white.withOpacity(0.85),
    );
    // Boisson
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFBD31F), Color(0xFFE2B60E)],
        ).createShader(body.outerRect),
    );
    // Reflet
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.16, h * 0.3, w * 0.08, h * 0.5), const Radius.circular(4)),
      Paint()..color = Colors.white.withOpacity(0.35),
    );
    // Mousse
    final foam = Paint()..color = Colors.white;
    for (final c in [
      Offset(w * 0.16, h * 0.18), Offset(w * 0.32, h * 0.12), Offset(w * 0.5, h * 0.15), Offset(w * 0.64, h * 0.19),
    ]) {
      canvas.drawCircle(c, w * 0.13, foam);
    }
    // Contour
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withOpacity(0.9),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BubblesPainter extends CustomPainter {
  final double t;
  _BubblesPainter(this.t);

  static final _rand = math.Random(7);
  static final List<List<double>> _bubbles = List.generate(
    26,
    (_) => [_rand.nextDouble(), 0.4 + _rand.nextDouble() * 0.6, 3 + _rand.nextDouble() * 7, _rand.nextDouble()],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final b in _bubbles) {
      final progress = (t * b[1] + b[3]) % 1.0;
      final x = b[0] * size.width + math.sin(progress * math.pi * 3) * 10;
      final y = size.height * (1 - progress);
      paint.color = const Color(0xFFFBD31F).withOpacity(0.35 * (1 - progress));
      canvas.drawCircle(Offset(x, y), b[2], paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BubblesPainter old) => old.t != t;
}
