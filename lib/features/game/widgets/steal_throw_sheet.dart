import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/game/models/game_player.dart';
import 'package:touchly/features/game/widgets/physical_card.dart' show GoBurst, countdownLabel;

/// Lancer d'une carte « Vol de point ».
///
/// Le voleur ne prend pas le point automatiquement :
/// 1. « Tiens-toi prêt » : une main élastique surgit du bas, le voleur se
///    met en position, puis on appuie sur « C'est parti ! » ;
/// 2. l'appli lance « 3, 2, 1, GO ! » (à voix haute si [announce] est
///    fourni) et le voleur lance sa main élastique ;
/// 3. le maître du jeu indique s'il a réussi ou raté.
///
/// Renvoie :
/// - true  : réussi, le point est volé ;
/// - false : raté, la carte est perdue sans gagner de point ;
/// - null  : annulé avant le GO, la carte est gardée.
///
/// [countdown] = false pour une saisie après coup (rattrapage des manches
/// jouées en démo) : on demande directement le résultat du lancer.
Future<bool?> showStealThrowSheet(
  BuildContext context, {
  required GamePlayer thief,
  required GamePlayer victim,
  ValueChanged<String>? announce,
  bool countdown = true,
}) {
  HapticFeedback.mediumImpact();
  return showModalBottomSheet<bool>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _StealThrowSheet(
      thief: thief,
      victim: victim,
      announce: announce,
      countdown: countdown,
    ),
  );
}

/// Hauteur de la zone animée (main « Prêt ? », puis 3, 2, 1, GO !).
const double _stageHeight = 220;

/// Étapes du lancer.
enum _ThrowStep {
  /// Le voleur se prépare ; le décompte démarre quand on appuie.
  ready,

  /// « 3, 2, 1… »
  counting,

  /// GO donné : on attend Réussi / Raté.
  thrown,
}

class _StealThrowSheet extends StatefulWidget {
  final GamePlayer thief;
  final GamePlayer victim;
  final ValueChanged<String>? announce;
  final bool countdown;

  const _StealThrowSheet({
    required this.thief,
    required this.victim,
    required this.announce,
    required this.countdown,
  });

  @override
  State<_StealThrowSheet> createState() => _StealThrowSheetState();
}

class _StealThrowSheetState extends State<_StealThrowSheet> {
  late _ThrowStep _step = widget.countdown ? _ThrowStep.ready : _ThrowStep.thrown;

  /// 3, 2, 1, puis 0 = « GO ! ».
  int _count = 3;

  Timer? _timer;

  /// « C'est parti ! » : lance le décompte.
  void _start() {
    if (_step != _ThrowStep.ready) return;
    setState(() => _step = _ThrowStep.counting);
    _tick(3);
  }

  void _tick(int value) {
    if (!mounted) return;
    setState(() => _count = value);
    widget.announce?.call(value == 0 ? 'Go !' : '$value');
    if (value == 0) {
      HapticFeedback.heavyImpact();
      setState(() => _step = _ThrowStep.thrown);
      return;
    }
    HapticFeedback.selectionClick();
    _timer = Timer(const Duration(milliseconds: 750), () => _tick(value - 1));
  }

  void _finish(bool? hit) {
    _timer?.cancel();
    if (hit != null) HapticFeedback.mediumImpact();
    Navigator.pop(context, hit);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _subtitle {
    final thief = widget.thief.name;
    if (!widget.countdown) return 'Le lancer a-t-il réussi ?';
    return switch (_step) {
      _ThrowStep.ready => '$thief, tiens-toi prêt : main élastique en position ! Le décompte démarre quand tu appuies.',
      _ThrowStep.counting => 'Au GO !, lance ta main élastique.',
      _ThrowStep.thrown => 'Alors, réussi ou raté ?',
    };
  }

  @override
  Widget build(BuildContext context) {
    final thief = widget.thief.name;
    final victim = widget.victim.name;

    return PopScope(
      // Retour : annule tant que le GO n'est pas donné, sinon il faut
      // choisir Réussi ou Raté.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step != _ThrowStep.thrown) _finish(null);
      },
      child: Container(
        decoration: touchlySheetDecoration(),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: StickerBadge(
                  label: 'Vol de point',
                  icon: Icons.back_hand_rounded,
                  color: TouchlyColors.cardViolet,
                  textColor: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '$thief tente de voler un point à $victim',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: TouchlyFonts.card,
                  color: TouchlyColors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
                ),
              ),
              const SizedBox(height: 6),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  _subtitle,
                  key: ValueKey(_step),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 14, fontWeight: FontWeight.w600, height: 1.35),
                ),
              ),
              if (widget.countdown) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: _stageHeight,
                  child: _step == _ThrowStep.ready
                      ? const _ReadyHand()
                      : Center(child: GoBurst(label: countdownLabel(_count))),
                ),
              ] else
                const SizedBox(height: 18),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOutBack,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(anim), child: child),
                ),
                child: switch (_step) {
                  _ThrowStep.ready => Column(
                      key: const ValueKey('ready'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StickerButton(
                          label: "C'est parti !",
                          icon: Icons.play_arrow_rounded,
                          height: 60,
                          onTap: () {
                            HapticFeedback.mediumImpact();
                            _start();
                          },
                        ),
                        const SizedBox(height: 6),
                        _CancelLink(onTap: () => _finish(null)),
                      ],
                    ),
                  _ThrowStep.counting => _CancelLink(key: const ValueKey('counting'), onTap: () => _finish(null)),
                  _ThrowStep.thrown => Column(
                      key: const ValueKey('result'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Expanded(
                            child: _ResultButton(
                              label: 'Raté',
                              icon: Icons.close_rounded,
                              color: TouchlyColors.brandRed,
                              onTap: () => _finish(false),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ResultButton(
                              label: 'Réussi',
                              icon: Icons.check_rounded,
                              color: TouchlyColors.cardGreen,
                              onTap: () => _finish(true),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        Text(
                          'Réussi : +1 point pour $thief, −1 pour $victim.\nRaté : pas de point, la carte est perdue.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.85), fontSize: 12, height: 1.4),
                        ),
                      ],
                    ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// « Prêt ? » : une vraie main élastique Touchly surgit du bas avec un
/// rebond élastique, puis se balance doucement en attendant le décompte.
/// Le bas du bras se fond dans la fenêtre.
class _ReadyHand extends StatefulWidget {
  const _ReadyHand();

  @override
  State<_ReadyHand> createState() => _ReadyHandState();
}

class _ReadyHandState extends State<_ReadyHand> with TickerProviderStateMixin {
  static const double _handWidth = 300;
  static const double _tilt = -0.61; // ≈ −35° : doigts vers le haut

  /// Entrée : la main monte depuis le bas.
  late final AnimationController _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..forward();

  /// Attente : léger balancement.
  late final AnimationController _sway = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  // Un seul rebond, discret (dépassement ≈ 9 %).
  late final Animation<double> _lift = CurvedAnimation(parent: _rise, curve: const ElasticOutCurve(0.7));
  late final Animation<double> _pop = CurvedAnimation(
    parent: _rise,
    curve: const Interval(0.25, 0.65, curve: Curves.easeOutBack),
  );

  @override
  void dispose() {
    _rise.dispose();
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      // Le bras disparaît en douceur vers le bas.
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.7, 1],
      ).createShader(bounds),
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, box) => Stack(clipBehavior: Clip.none, children: [
            // La main, centrée, qui monte puis se balance.
            Positioned(
              left: (box.maxWidth - _handWidth) / 2 + 10,
              bottom: -125,
              width: _handWidth,
              child: AnimatedBuilder(
                animation: Listenable.merge([_rise, _sway]),
                builder: (context, child) {
                  final sway = (Curves.easeInOut.transform(_sway.value) - 0.5) * 0.09;
                  return Transform.translate(
                    offset: Offset(0, (1 - _lift.value) * 260),
                    child: Transform.rotate(
                      angle: _tilt + sway,
                      alignment: const Alignment(-0.2, 1),
                      child: child,
                    ),
                  );
                },
                child: Image.asset(
                  'lib/assets/images/hands/hand_blue_reach.png',
                  width: _handWidth,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            // « PRÊT ? »
            Positioned(
              left: 4,
              top: 18,
              child: ScaleTransition(
                scale: _pop,
                child: Transform.rotate(
                  angle: -0.14,
                  child: const StrokeText(
                    'PRÊT ?',
                    strokeColor: TouchlyColors.ink,
                    strokeWidth: 6,
                    style: TextStyle(fontFamily: TouchlyFonts.display, fontSize: 32, color: TouchlyColors.yellow),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// « Annuler (la carte est gardée) ».
class _CancelLink extends StatelessWidget {
  final VoidCallback onTap;
  const _CancelLink({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: Center(
          child: TextButton(
            onPressed: onTap,
            child: Text(
              'Annuler (la carte est gardée)',
              style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.9), fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
}

/// Gros bouton Réussi / Raté.
class _ResultButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ResultButton({required this.label, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => StickerButton(
        label: label,
        icon: icon,
        color: color,
        textColor: Colors.white,
        height: 60,
        onTap: onTap,
      );
}
