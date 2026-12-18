import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:url_launcher/url_launcher.dart';

// ═════════════════════════════════════════════
//  Écran question / réponse façon jeu physique
//  (partagé par la partie normale et la démo)
// ═════════════════════════════════════════════

/// Les cartes question du jeu existent en bleu et en rouge, en alternance.
enum CardTone { blue, red }

CardTone cardToneFor(int questionNumber) => questionNumber.isOdd ? CardTone.blue : CardTone.red;

class _ToneStyle {
  final Color base;
  final Color light;
  final Color dark;
  final Color band; // bande centrale unie (question + réponses)
  final String leftHand;
  final String rightHand;
  const _ToneStyle(this.base, this.light, this.dark, this.band, this.leftHand, this.rightHand);
}

// Comme les cartes imprimées : la bande centrale de la carte bleue est un
// peu plus foncée que ses bords, celle de la carte rouge est du même rouge.
const _blueTone = _ToneStyle(
  TouchlyColors.questionBlue, Color(0xFF5AAEE2), Color(0xFF1F6FAE), Color(0xFF3191CB), 'red', 'green',
);
const _redTone = _ToneStyle(
  TouchlyColors.questionRed, Color(0xFFEE6763), Color(0xFFBF1F1D), TouchlyColors.questionRed, 'blue', 'yellow',
);

_ToneStyle _styleOf(CardTone t) => t == CardTone.blue ? _blueTone : _redTone;

/// Carte question, comme les cartes imprimées (dernière version) : traits BD
/// en haut et en bas, « Question N » en Luckiest Guy cerclé de blanc, bande
/// centrale unie avec la question et les réponses en Montserrat noir cerclé
/// de blanc, réponses précédées des cartes A / B / C, et deux mains
/// élastiques dans les coins du bas.
class PhysicalQuestionCard extends StatelessWidget {
  final int number;
  final String question;
  final List<String> answers; // A, B, C
  final String correctLetter;
  final bool showAnswers;

  /// Nombre de réponses déjà annoncées par la voix : elles apparaissent
  /// une par une (3 = toutes).
  final int answersShown;
  final bool revealed;

  /// Ce que la voix est en train de lire : -1 = la question,
  /// 0 / 1 / 2 = la réponse A / B / C, null = rien.
  final int? readingIndex;

  /// Petite étiquette au-dessus du titre (thème d'origine en Mix…).
  final Widget? tag;

  /// Calque par-dessus la carte (explosion « GO ! »).
  final Widget? overlay;

  const PhysicalQuestionCard({
    super.key,
    required this.number,
    required this.question,
    required this.answers,
    required this.correctLetter,
    required this.showAnswers,
    this.answersShown = 3,
    required this.revealed,
    this.readingIndex,
    this.tag,
    this.overlay,
  });

  static const _letters = ['A', 'B', 'C'];
  static const _cardAngles = [-0.07, 0.05, -0.04];

  /// Réponses visibles : non vides, et déjà annoncées par la voix.
  List<int> get _shownAnswers => [
        for (var i = 0; i < 3 && i < answers.length && i < answersShown; i++)
          if (answers[i].trim().isNotEmpty) i,
      ];

  double get _questionSize {
    final n = question.length;
    if (n <= 55) return 23;
    if (n <= 100) return 20.5;
    if (n <= 150) return 18.5;
    return 17;
  }

  @override
  Widget build(BuildContext context) {
    final tone = _styleOf(cardToneFor(number));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 7)),
          BoxShadow(color: Color(0x55000000), blurRadius: 30, offset: Offset(0, 16)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(children: [
          // Traits BD (visibles en haut et en bas, autour de la bande).
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: RaysPainter(
                  base: tone.base,
                  light: tone.light,
                  dark: tone.dark,
                  center: const Offset(0.5, 0.45),
                ),
              ),
            ),
          ),
          _CardHand(color: tone.leftHand, left: true),
          _CardHand(color: tone.rightHand, left: false),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Haut de la carte : le titre sur les traits.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (tag != null) ...[tag!, const SizedBox(height: 10)],
                  StrokeText(
                    'Question $number',
                    strokeWidth: 6,
                    style: const TextStyle(
                      fontFamily: TouchlyFonts.display,
                      fontSize: 32,
                      color: TouchlyColors.ink,
                      height: 1.15,
                    ),
                  ),
                ]),
              ),
              // Bande centrale unie : la question et les réponses.
              Container(
                width: double.infinity,
                color: tone.band,
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedScale(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutBack,
                    scale: readingIndex == -1 ? 1.03 : 1,
                    child: StrokeText(
                      question,
                      strokeWidth: 3.5,
                      style: TextStyle(
                        fontFamily: TouchlyFonts.card,
                        fontWeight: FontWeight.w800,
                        fontSize: _questionSize,
                        color: TouchlyColors.ink,
                        height: 1.28,
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: !showAnswers || _shownAnswers.isEmpty
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: Column(
                              children: [
                                // Une réponse vide n'est pas affichée (questions Vrai / Faux).
                                for (final i in _shownAnswers)
                                  Padding(
                                    padding: EdgeInsets.only(bottom: i != _shownAnswers.last ? 12 : 0),
                                    child: PhysicalAnswerRow(
                                      letter: _letters[i],
                                      text: answers[i],
                                      cardAngle: _cardAngles[i],
                                      reading: readingIndex == i,
                                      revealed: revealed,
                                      isCorrect: _letters[i] == correctLetter,
                                      delayMs: 90 * i,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                  ),
                ]),
              ),
              // Bas de la carte : les traits et les deux mains.
              const SizedBox(height: 62),
            ],
          ),
          if (overlay != null) Positioned.fill(child: IgnorePointer(child: Center(child: overlay))),
        ]),
      ),
    );
  }
}

/// Main élastique posée dans un coin bas de la carte, doigts vers le haut,
/// le bras sort par le bas (comme sur les cartes imprimées).
class _CardHand extends StatelessWidget {
  final String color;
  final bool left;
  const _CardHand({required this.color, required this.left});

  @override
  Widget build(BuildContext context) {
    const w = 104.0;
    final aspect = color == 'yellow' ? 596 / 720 : (color == 'red' ? 333 / 720 : 311 / 720);
    final pivot = color == 'yellow'
        ? const Offset(0.852, 0.242)
        : (color == 'red' ? const Offset(0.855, 0.366) : const Offset(0.853, 0.405));
    final h = w * aspect;
    final flip = !left;
    final px = flip ? 1 - pivot.dx : pivot.dx;
    final py = pivot.dy;
    const fromSide = 40.0; // centre de la paume ↔ bord de la carte
    const fromBottom = 30.0;

    Widget img = Image.asset('lib/assets/images/hands/hand_$color.png',
        width: w, height: h, fit: BoxFit.fill, gaplessPlayback: true);
    if (flip) img = Transform.flip(flipX: true, child: img);
    final hand = Transform.rotate(
      angle: left ? -1.32 : 1.32,
      alignment: Alignment(px * 2 - 1, py * 2 - 1),
      child: img,
    );
    final bottom = fromBottom - h * (1 - py);
    return left
        ? Positioned(left: fromSide - px * w, bottom: bottom, width: w, height: h, child: IgnorePointer(child: hand))
        : Positioned(
            right: fromSide - (1 - px) * w, bottom: bottom, width: w, height: h, child: IgnorePointer(child: hand));
  }
}

/// Une réponse : la carte A / B / C du jeu, puis la réponse dans une boîte
/// transparente (texte noir cerclé de blanc, comme sur les cartes imprimées).
/// S'anime quand la voix la lit et à la révélation.
class PhysicalAnswerRow extends StatelessWidget {
  final String letter;
  final String text;
  final double cardAngle;
  final bool reading;
  final bool revealed;
  final bool isCorrect;
  final int delayMs;

  const PhysicalAnswerRow({
    super.key,
    required this.letter,
    required this.text,
    required this.cardAngle,
    required this.reading,
    required this.revealed,
    required this.isCorrect,
    this.delayMs = 0,
  });

  @override
  Widget build(BuildContext context) {
    final showCorrect = revealed && isCorrect;
    final showWrong = revealed && !isCorrect;

    final row = AnimatedOpacity(
      duration: const Duration(milliseconds: 350),
      opacity: showWrong ? 0.42 : 1,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutBack,
        scale: showCorrect ? 1.05 : (reading ? 1.035 : 1),
        child: Row(children: [
          AnimatedRotation(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            turns: (reading || showCorrect ? cardAngle * -1.6 : cardAngle) / (2 * math.pi),
            child: AnimatedScale(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              scale: reading || showCorrect ? 1.12 : 1,
              child: AnswerLetterCard(letter: letter, width: 42),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Stack(clipBehavior: Clip.none, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                decoration: BoxDecoration(
                  color: showCorrect
                      ? TouchlyColors.cardGreen
                      : Colors.white.withOpacity(reading ? 0.30 : 0.16),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: showCorrect || reading ? Colors.white : Colors.white.withOpacity(0.7),
                    width: reading ? 3.5 : 2,
                  ),
                  boxShadow: showCorrect
                      ? const [BoxShadow(color: TouchlyColors.cardGreenDeep, offset: Offset(0, 3.5))]
                      : null,
                ),
                child: Row(children: [
                  Expanded(
                    child: StrokeText(
                      text,
                      textAlign: TextAlign.left,
                      strokeWidth: 3,
                      strokeColor: showCorrect ? TouchlyColors.ink : Colors.white,
                      style: TextStyle(
                        fontFamily: TouchlyFonts.card,
                        fontWeight: FontWeight.w800,
                        fontSize: 16.5,
                        height: 1.2,
                        color: showCorrect ? Colors.white : TouchlyColors.ink,
                      ),
                    ),
                  ),
                  if (showCorrect) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.check_circle_rounded, color: Colors.white, size: 24),
                  ],
                ]),
              ),
              if (showCorrect)
                const Positioned(
                  top: -14,
                  right: -6,
                  child: _PopIn(
                    child: StickerBadge(
                      label: 'BONNE RÉPONSE !',
                      fontSize: 11,
                      angle: 0.07,
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );

    // Les réponses arrivent l'une après l'autre.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Interval(delayMs / (420 + delayMs), 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
      ),
      child: row,
    );
  }
}

class _PopIn extends StatelessWidget {
  final Widget child;
  const _PopIn({required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 600),
        curve: Curves.elasticOut,
        builder: (context, t, child) => Transform.scale(scale: t, child: child),
        child: child,
      );
}

/// Texte de l'explosion pendant le décompte : « 3 », « 2 », « 1 », puis « GO ! ».
String countdownLabel(int? value) => value == null || value <= 0 ? 'GO !' : '$value';

/// Explosion BD « 3, 2, 1, GO ! » posée sur la carte au signal de départ.
class GoBurst extends StatelessWidget {
  final String label;
  const GoBurst({super.key, this.label = 'GO !'});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(label),
      tween: Tween(begin: 0.2, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder: (context, t, child) => Transform.rotate(
        angle: -0.08 * t,
        child: Transform.scale(scale: t, child: child),
      ),
      child: SizedBox.square(
        dimension: 190,
        child: Stack(alignment: Alignment.center, children: [
          const Positioned.fill(child: CustomPaint(painter: _StarBurstPainter())),
          StrokeText(
            label,
            strokeColor: TouchlyColors.ink,
            strokeWidth: 9,
            style: const TextStyle(fontFamily: TouchlyFonts.display, fontSize: 56, color: Colors.white),
          ),
        ]),
      ),
    );
  }
}

class _StarBurstPainter extends CustomPainter {
  const _StarBurstPainter();

  Path _star(Offset c, double r, double inner, int spikes) {
    final p = Path();
    for (var i = 0; i < spikes * 2; i++) {
      final a = -math.pi / 2 + i * math.pi / spikes;
      final rr = i.isEven ? r : r * inner;
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawPath(_star(c + const Offset(0, 6), r, 0.72, 16), Paint()..color = TouchlyColors.ink);
    canvas.drawPath(_star(c, r, 0.72, 16), Paint()..color = TouchlyColors.brandRed);
    canvas.drawPath(_star(c, r * 0.86, 0.74, 16), Paint()..color = TouchlyColors.burstYellow);
    canvas.drawPath(_star(c, r * 0.66, 0.8, 16), Paint()..color = TouchlyColors.brandYellow);
  }

  @override
  bool shouldRepaint(_StarBurstPainter old) => false;
}

/// Mèche du temps de réponse : la bombe se consume jusqu'à la révélation.
class FuseTimerBar extends StatelessWidget {
  final int secondsLeft;
  final double progress; // 1 → 0
  const FuseTimerBar({super.key, required this.secondsLeft, required this.progress});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      decoration: touchlyGlass(radius: 22),
      child: Row(children: [
        const Text('💣', style: TextStyle(fontSize: 26)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(
              'À vos mains !',
              style: TextStyle(
                fontFamily: TouchlyFonts.card,
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: Colors.white,
                shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 1.5))],
              ),
            ),
            const SizedBox(height: 6),
            LayoutBuilder(builder: (context, c) {
              return TweenAnimationBuilder<double>(
                tween: Tween(end: progress.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 950),
                curve: Curves.linear,
                builder: (context, p, _) => SizedBox(
                  height: 16,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Container(
                      decoration: BoxDecoration(
                        color: TouchlyColors.ink.withOpacity(0.30),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: TouchlyColors.ink, width: 2),
                      ),
                    ),
                    Container(
                      width: math.max(16, c.maxWidth * p),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [TouchlyColors.brandRed, TouchlyColors.burstYellow, TouchlyColors.brandYellow],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: TouchlyColors.ink, width: 2),
                      ),
                    ),
                    Positioned(
                      left: math.max(16, c.maxWidth * p) - 12,
                      top: -6,
                      child: const Text('✨', style: TextStyle(fontSize: 18)),
                    ),
                  ]),
                ),
              );
            }),
          ]),
        ),
        const SizedBox(width: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
          child: Text(
            '$secondsLeft',
            key: ValueKey(secondsLeft),
            style: TextStyle(
              fontFamily: TouchlyFonts.display,
              fontSize: 34,
              color: secondsLeft <= 2 ? TouchlyColors.brandRed : Colors.white,
              shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))],
            ),
          ),
        ),
      ]),
    );
  }
}

/// Bandeau « la voix lit » + bouton Passer.
class ReadingAloudBar extends StatefulWidget {
  final String label;
  final VoidCallback onSkip;
  const ReadingAloudBar({super.key, required this.label, required this.onSkip});

  @override
  State<ReadingAloudBar> createState() => _ReadingAloudBarState();
}

class _ReadingAloudBarState extends State<ReadingAloudBar> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  static const _barColors = [TouchlyColors.cardRed, TouchlyColors.cardBlue, TouchlyColors.cardGreen];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: touchlyGlass(radius: 22),
      child: Row(children: [
        SizedBox(
          width: 44,
          height: 26,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: List.generate(5, (i) {
                final t = (_ctrl.value + i * 0.17) % 1.0;
                final h = 7 + (1 - (t - 0.5).abs() * 2) * 19;
                return Container(
                  width: 5,
                  height: h,
                  decoration: BoxDecoration(
                    color: _barColors[i % 3],
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            widget.label,
            style: const TextStyle(
              fontFamily: TouchlyFonts.card,
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              color: Colors.white,
              shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 1.5))],
            ),
          ),
        ),
        StickerButton(
          label: 'Passer',
          icon: Icons.skip_next_rounded,
          height: 38,
          expand: false,
          color: TouchlyColors.brandYellow,
          onTap: widget.onSkip,
        ),
      ]),
    );
  }
}

/// Étape en cours (lecture, GO, réponses, révélation).
class GameStepChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  const GameStepChip({super.key, required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
      child: StickerBadge(
        key: ValueKey(label),
        label: label.toUpperCase(),
        icon: icon,
        color: color,
        fontSize: 12.5,
        angle: -0.025,
      ),
    );
  }
}

/// « Temps écoulé » : juste le texte, sans cadre, pour ne pas charger
/// l'écran en rouge (le badge du haut est déjà rouge).
class TimeUpSticker extends StatelessWidget {
  const TimeUpSticker({super.key});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: ((t - 0.85) / 0.15).clamp(0.0, 1.0),
        child: Transform.scale(scale: t, child: child),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('⏰', style: TextStyle(fontSize: 22)),
          SizedBox(width: 10),
          Flexible(
            child: Text(
              'Temps écoulé ! Voici la réponse…',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TouchlyFonts.card,
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: Colors.white,
                shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// « Le savais-tu ? » : l'anecdote dans une boîte transparente, source en bas.
/// Elle n'est plus lue par la voix : les joueurs la lisent tranquillement.
class AnecdoteSticker extends StatefulWidget {
  final String anecdote;
  final String? source;
  final String? sourceUrl;

  const AnecdoteSticker({super.key, required this.anecdote, this.source, this.sourceUrl});

  @override
  State<AnecdoteSticker> createState() => _AnecdoteStickerState();
}

class _AnecdoteStickerState extends State<AnecdoteSticker> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
  late final Animation<double> _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  late final Animation<Offset> _slide = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
      .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _openSource() async {
    final uri = Uri.tryParse(widget.sourceUrl?.trim() ?? '');
    if (uri == null || !uri.hasScheme) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Échec silencieux : pas critique, on ne bloque pas la partie.
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSource = widget.source != null && widget.source!.trim().isNotEmpty;
    final hasLink = widget.sourceUrl != null && widget.sourceUrl!.trim().isNotEmpty;

    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 4, bottom: 16),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: touchlyGlass(radius: 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1.0),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: touchlySticker(
                    color: TouchlyColors.brandYellow,
                    shape: BoxShape.circle,
                    borderWidth: 2.5,
                    depth: 2.5,
                  ),
                  child: const Center(child: Text('💡', style: TextStyle(fontSize: 19))),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Le savais-tu ?',
                  style: TextStyle(
                    fontFamily: TouchlyFonts.card,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    color: Colors.white,
                    shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Text(
              widget.anecdote,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.42,
              ),
            ),
            if (hasSource) ...[
              const SizedBox(height: 12),
              Container(height: 1.5, color: Colors.white.withOpacity(0.18)),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: hasLink ? _openSource : null,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                    hasLink ? Icons.link_rounded : Icons.info_outline_rounded,
                    size: 14,
                    color: TouchlyColors.yellow,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      'Source : ${widget.source}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: TouchlyColors.yellow,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        decoration: hasLink ? TextDecoration.underline : TextDecoration.none,
                        decorationColor: TouchlyColors.yellow,
                      ),
                    ),
                  ),
                ]),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Fond plein écran des pages de jeu (chargement, message).
class GameFullScreen extends StatelessWidget {
  final Widget child;
  const GameFullScreen({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: TouchlyBackground(child: SafeArea(child: child)));
}

/// Mise en page de l'écran de jeu.
/// - Téléphone et tablette en portrait : la carte, puis les commandes dessous.
/// - Écran large en paysage (tablette) : la carte à gauche, les commandes à
///   droite, pour tout voir sans faire défiler.
class GameStageLayout extends StatelessWidget {
  final Widget card;
  final List<Widget> controls;
  final EdgeInsets padding;

  const GameStageLayout({
    super.key,
    required this.card,
    required this.controls,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 840 && c.maxWidth > c.maxHeight * 1.15;
      final Widget body = wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 11, child: card),
              const SizedBox(width: 28),
              Expanded(
                flex: 9,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(children: controls),
                ),
              ),
            ])
          : ConstrainedBox(
              // En portrait sur tablette, la carte garde une taille de « vraie carte ».
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(children: [card, const SizedBox(height: 18), ...controls]),
            );
      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: padding,
        child: Center(child: body),
      );
    });
  }
}
