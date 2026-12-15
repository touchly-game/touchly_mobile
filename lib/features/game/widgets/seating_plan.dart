import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

// ─────────────────────────────────────────────
//  Plan de table — récap avant de lancer la partie.
//
//  Les joueurs sont assis autour d'une table vue du dessus, dans le sens
//  des aiguilles d'une montre (place 1 en haut). On échange deux places
//  en touchant deux joueurs, ou en faisant glisser un joueur sur une
//  autre place. Toucher un joueur montre ses voisins : le suivant dans le
//  sens des aiguilles d'une montre est à sa GAUCHE (joueur face au
//  centre), le précédent à sa DROITE — exactement ce qu'utilisent les
//  cartes Chance pour transmettre une bombe (voir GameTable).
//
//  [onConfirm] et [onBack] reçoivent l'ordre choisi : les indices de
//  [names] dans l'ordre des places.
// ─────────────────────────────────────────────
class SeatingPlanView extends StatefulWidget {
  /// Noms dans l'ordre actuel des places.
  final List<String> names;

  /// Petite étiquette à côté du titre (thème, championnat…).
  final String? badge;

  final String confirmLabel;
  final IconData confirmIcon;
  final bool loading;
  final ValueChanged<List<int>> onConfirm;
  final ValueChanged<List<int>> onBack;

  const SeatingPlanView({
    super.key,
    required this.names,
    this.badge,
    required this.confirmLabel,
    this.confirmIcon = Icons.rocket_launch_rounded,
    this.loading = false,
    required this.onConfirm,
    required this.onBack,
  });

  @override
  State<SeatingPlanView> createState() => _SeatingPlanViewState();
}

class _SeatingPlanViewState extends State<SeatingPlanView> {
  /// Place k → indice du joueur dans [SeatingPlanView.names].
  late List<int> _seats = List.generate(widget.names.length, (i) => i);

  /// Place touchée (en attente d'un échange).
  int? _selected;

  final _rand = math.Random();

  int get _n => _seats.length;

  // Géométrie de la table, mise à jour à chaque construction.
  double _stageCenterY = 0;
  double _stageRing = 0;

  @override
  void didUpdateWidget(SeatingPlanView old) {
    super.didUpdateWidget(old);
    // Noms reçus déjà rangés dans l'ordre choisi (ou liste changée) :
    // on repart de cet ordre-là.
    if (!_sameNames(old.names, widget.names)) {
      _seats = List.generate(widget.names.length, (i) => i);
      _selected = null;
    }
  }

  static bool _sameNames(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Color _colorOf(int person) => TouchlyColors.avatarPalette[person % TouchlyColors.avatarPalette.length];

  String _nameAt(int seat) => widget.names[_seats[seat]];

  /// Voisin de gauche = place suivante (sens des aiguilles d'une montre).
  int _leftOf(int seat) => (seat + 1) % _n;
  int _rightOf(int seat) => (seat - 1 + _n) % _n;

  void _swap(int a, int b) {
    if (a == b) return;
    HapticFeedback.mediumImpact();
    setState(() {
      final t = _seats[a];
      _seats[a] = _seats[b];
      _seats[b] = t;
      _selected = null;
    });
  }

  void _tapSeat(int seat) {
    final sel = _selected;
    if (sel == null) {
      HapticFeedback.selectionClick();
      setState(() => _selected = seat);
    } else if (sel == seat) {
      HapticFeedback.selectionClick();
      setState(() => _selected = null);
    } else {
      _swap(sel, seat);
    }
  }

  void _shuffle() {
    if (_n < 2) return;
    HapticFeedback.mediumImpact();
    setState(() {
      final before = [..._seats];
      do {
        _seats.shuffle(_rand);
      } while (_n > 2 && _listEquals(before, _seats));
      if (_n == 2) _seats = before.reversed.toList();
      _selected = null;
    });
  }

  static bool _listEquals(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack([..._seats]);
      },
      child: Column(children: [
        // ── En-tête ──
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Row(children: [
            Pressable(
              onTap: () => widget.onBack([..._seats]),
              child: Container(
                width: 42,
                height: 42,
                decoration: touchlyGlass(shape: BoxShape.circle, opacity: 0.14, borderWidth: 2, border: Colors.white.withOpacity(0.8)),
                child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 21),
              ),
            ),
            const SizedBox(width: 12),
            const Text('Plan de table',
                maxLines: 1,
                style: TextStyle(
                    fontFamily: TouchlyFonts.card,
                    color: TouchlyColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))])),
            const SizedBox(width: 10),
            Expanded(
              child: widget.badge == null
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: Alignment.centerRight,
                      child: StickerBadge(
                          label: widget.badge!, color: TouchlyColors.cardBlue, fontSize: 11, angle: 0.03),
                    ),
            ),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 2, 24, 0),
          child: Text(
            'Vérifie que chacun est à sa place, dans le sens des aiguilles d\'une montre : '
            'l\'appli s\'en sert pour savoir qui est à gauche et à droite de qui.',
            style: TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, height: 1.35),
          ),
        ),

        // ── La table ──
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final w = math.min(box.maxWidth - 24, box.maxHeight - 36).clamp(220.0, 420.0);
            return Center(child: SizedBox(width: w, height: w + 36, child: _stage(w)));
          }),
        ),

        // ── Info : sélection / voisins ──
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _selected == null ? _hint() : _neighborsInfo(_selected!),
          ),
        ),

        // ── Actions ──
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
          child: Pressable(
            onTap: _n > 1 ? _shuffle : null,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: TouchlyColors.ink.withOpacity(0.25),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: TouchlyColors.yellow.withOpacity(0.9), width: 2.5),
              ),
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.shuffle_rounded, size: 18, color: TouchlyColors.yellow),
                SizedBox(width: 8),
                Text('Mélanger les places',
                    style: TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.yellow, fontSize: 15)),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: StickerButton(
            label: widget.confirmLabel,
            icon: widget.confirmIcon,
            height: 58,
            loading: widget.loading,
            onTap: widget.loading ? null : () => widget.onConfirm([..._seats]),
          ),
        ),
      ]),
    );
  }

  Widget _hint() => const Row(
        key: ValueKey('hint'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.touch_app_rounded, color: TouchlyColors.yellow, size: 17),
          SizedBox(width: 6),
          Flexible(
            child: Text(
              'Touche deux joueurs pour les échanger, ou fais-en glisser un sur une autre place.',
              textAlign: TextAlign.center,
              style: TextStyle(color: TouchlyColors.white, fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.3),
            ),
          ),
        ],
      );

  Widget _neighborsInfo(int seat) {
    Widget tag(String label, Color color, String name) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: touchlySticker(color: color, radius: 8, borderWidth: 1.5, depth: 1.5),
            child: Text(label,
                style: const TextStyle(fontFamily: TouchlyFonts.display, color: Colors.white, fontSize: 10.5)),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontFamily: TouchlyFonts.card, color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
          ),
        ]);
    return Container(
      key: ValueKey('sel-$seat-${_seats.join()}'),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: touchlyGlass(radius: 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${_nameAt(seat)} · touche une autre place pour échanger',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, fontWeight: FontWeight.w600)),
        if (_n > 2) ...[
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: tag('GAUCHE', TouchlyColors.cardBlue, _nameAt(_leftOf(seat)))),
            const SizedBox(width: 10),
            Expanded(child: tag('DROITE', TouchlyColors.cardRed, _nameAt(_rightOf(seat)))),
          ]),
        ] else if (_n == 2) ...[
          const SizedBox(height: 6),
          tag('EN FACE', TouchlyColors.cardBlue, _nameAt(_leftOf(seat))),
        ],
      ]),
    );
  }

  /// Table vue du dessus + places autour.
  Widget _stage(double w) {
    final cx = w / 2, cy = w / 2 + 18;
    final ring = w * 0.36; // rayon du cercle des places
    final table = w * 0.44; // diamètre de la table
    const avatar = 56.0;
    final seatW = (2 * math.pi * ring / math.max(_n, 1) - 6).clamp(64.0, 96.0);
    final sel = _selected;
    _stageCenterY = cy;
    _stageRing = ring;

    return Stack(clipBehavior: Clip.none, children: [
      // Cercle pointillé + flèches : le sens des aiguilles d'une montre.
      Positioned.fill(
        child: CustomPaint(painter: _ClockwiseRingPainter(count: _n, center: Offset(cx, cy), radius: ring)),
      ),
      // La table : traits BD et cartes A / B / C au centre, comme en vrai.
      Positioned(
        left: cx - table / 2,
        top: cy - table / 2,
        width: table,
        height: table,
        child: _Table(size: table),
      ),
      for (var seat = 0; seat < _n; seat++)
        _positionedSeat(
          seat: seat,
          center: Offset(
            cx + ring * math.cos(-math.pi / 2 + seat * 2 * math.pi / _n),
            cy + ring * math.sin(-math.pi / 2 + seat * 2 * math.pi / _n),
          ),
          avatar: avatar,
          seatW: seatW,
          role: sel == null || _n < 2
              ? _SeatRole.none
              : seat == sel
                  ? _SeatRole.selected
                  : (_n > 2 && seat == _leftOf(sel))
                      ? _SeatRole.left
                      : (_n > 2 && seat == _rightOf(sel))
                          ? _SeatRole.right
                          : (_n == 2 ? _SeatRole.facing : _SeatRole.none),
        ),
    ]);
  }

  /// Hauteur du prénom (étiquette + espace) au-dessus ou sous la pastille.
  static const _nameBlock = 29.0;

  Widget _positionedSeat({
    required int seat,
    required Offset center,
    required double avatar,
    required double seatW,
    required _SeatRole role,
  }) {
    final person = _seats[seat];
    // Places du haut : prénom au-dessus de la pastille, vers l'extérieur,
    // pour ne pas cacher la table.
    final nameAbove = center.dy < (_stageCenterY - _stageRing * 0.35);
    final token = _SeatToken(
      number: seat + 1,
      name: widget.names[person],
      color: _colorOf(person),
      avatar: avatar,
      width: seatW,
      role: role,
      nameAbove: nameAbove,
    );
    return AnimatedPositioned(
      key: ValueKey('person-$person'),
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeInOutCubic,
      left: center.dx - seatW / 2,
      top: center.dy - avatar / 2 - (nameAbove ? _nameBlock : 0),
      width: seatW,
      child: TweenAnimationBuilder<double>(
        // Arrivée des joueurs autour de la table, l'un après l'autre.
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 420 + 70 * person),
        curve: Interval((70 * person) / (420 + 70 * person), 1, curve: Curves.easeOutBack),
        builder: (context, t, child) => Transform.scale(scale: t.clamp(0.0, 1.2), child: child),
        child: DragTarget<int>(
          onWillAcceptWithDetails: (d) => d.data != seat,
          onAcceptWithDetails: (d) => _swap(d.data, seat),
          builder: (context, candidates, _) => LongPressDraggable<int>(
            data: seat,
            onDragStarted: () {
              HapticFeedback.selectionClick();
              setState(() => _selected = null);
            },
            feedback: Material(
              color: Colors.transparent,
              child: Transform.scale(
                scale: 1.15,
                child: _Avatar(color: _colorOf(person), name: widget.names[person], size: avatar, lifted: true),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.25, child: token),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _tapSeat(seat),
              child: candidates.isNotEmpty ? token.copyWith(role: _SeatRole.dropTarget) : token,
            ),
          ),
        ),
      ),
    );
  }
}

enum _SeatRole { none, selected, left, right, facing, dropTarget }

/// Un joueur assis : pastille, numéro de place, prénom.
class _SeatToken extends StatelessWidget {
  final int number;
  final String name;
  final Color color;
  final double avatar;
  final double width;
  final _SeatRole role;

  /// Prénom au-dessus de la pastille (places du haut de la table).
  final bool nameAbove;

  const _SeatToken({
    required this.number,
    required this.name,
    required this.color,
    required this.avatar,
    required this.width,
    required this.role,
    this.nameAbove = false,
  });

  _SeatToken copyWith({_SeatRole? role}) => _SeatToken(
        number: number,
        name: name,
        color: color,
        avatar: avatar,
        width: width,
        role: role ?? this.role,
        nameAbove: nameAbove,
      );

  @override
  Widget build(BuildContext context) {
    final selected = role == _SeatRole.selected;
    final (String? tag, Color tagColor) = switch (role) {
      _SeatRole.left => ('GAUCHE', TouchlyColors.cardBlue),
      _SeatRole.right => ('DROITE', TouchlyColors.cardRed),
      _SeatRole.facing => ('EN FACE', TouchlyColors.cardBlue),
      _ => (null, TouchlyColors.cardBlue),
    };
    final disc = Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        AnimatedScale(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          scale: selected || role == _SeatRole.dropTarget ? 1.14 : 1,
          child: _Avatar(
            color: color,
            name: name,
            size: avatar,
            glow: selected ? TouchlyColors.yellow : (role == _SeatRole.dropTarget ? Colors.white : null),
          ),
        ),
        // Numéro de la place
        Positioned(
          top: -4,
          left: -6,
          child: Container(
            width: 22,
            height: 22,
            decoration: touchlySticker(color: TouchlyColors.yellow, shape: BoxShape.circle, borderWidth: 1.8, depth: 1.5),
            child: Center(
              child: Text('$number',
                  style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 11.5)),
            ),
          ),
        ),
        // Voisin de la personne sélectionnée (côté opposé au prénom)
        if (tag != null)
          Positioned(
            top: nameAbove ? null : -16,
            bottom: nameAbove ? -14 : null,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(tag),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.elasticOut,
              builder: (context, t, child) => Transform.scale(scale: t, child: child),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: touchlySticker(color: tagColor, radius: 7, borderWidth: 1.5, depth: 1.5),
                child: Text(tag,
                    style: const TextStyle(fontFamily: TouchlyFonts.display, color: Colors.white, fontSize: 9.5)),
              ),
            ),
          ),
      ]);
    // Prénom
    final label = Container(
        constraints: BoxConstraints(maxWidth: width),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? TouchlyColors.yellow : TouchlyColors.ink.withOpacity(0.62),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? TouchlyColors.ink : Colors.white.withOpacity(0.35), width: 1.5),
        ),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: TouchlyFonts.card,
            color: selected ? TouchlyColors.ink : Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: nameAbove
          ? [label, const SizedBox(height: 5), disc]
          : [disc, const SizedBox(height: 5), label],
    );
  }
}

/// Pastille ronde du joueur (initiale), style autocollant.
class _Avatar extends StatelessWidget {
  final Color color;
  final String name;
  final double size;
  final Color? glow;
  final bool lifted;

  const _Avatar({required this.color, required this.name, required this.size, this.glow, this.lifted = false});

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: TouchlyColors.ink, width: 3),
        boxShadow: [
          if (glow != null) BoxShadow(color: glow!.withOpacity(0.75), blurRadius: 18, spreadRadius: 3),
          BoxShadow(color: TouchlyColors.ink, offset: Offset(0, lifted ? 8 : 3.5)),
        ],
      ),
      child: Container(
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withOpacity(0.85), width: 2)),
        child: Center(
          child: Text(
            initial,
            style: TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.onColor(color), fontSize: size * 0.4),
          ),
        ),
      ),
    );
  }
}

/// La table ronde vue du dessus : bord blanc, traits BD, cartes A / B / C.
class _Table extends StatelessWidget {
  final double size;
  const _Table({required this.size});

  @override
  Widget build(BuildContext context) {
    final card = size * 0.2;
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 6)),
          BoxShadow(color: Color(0x55000000), blurRadius: 28, offset: Offset(0, 14)),
        ],
      ),
      child: ClipOval(
        child: Stack(fit: StackFit.expand, children: [
          const RepaintBoundary(
            child: CustomPaint(
              painter: RaysPainter(
                base: TouchlyColors.questionBlue,
                light: Color(0xFF5AAEE2),
                dark: Color(0xFF1F6FAE),
                rays: 30,
              ),
            ),
          ),
          // Bande calme au centre, comme sur les cartes question.
          Center(
            child: Container(
              width: size * 0.62,
              height: size * 0.62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  const Color(0xFF3191CB),
                  const Color(0xFF3191CB).withOpacity(0),
                ]),
              ),
            ),
          ),
          // Les cartes réponses au centre de la table.
          Center(
            child: SizedBox(
              width: card * 2.6,
              height: card * 1.6,
              child: Stack(alignment: Alignment.center, children: [
                Transform.translate(
                  offset: Offset(-card * 0.72, card * 0.08),
                  child: AnswerLetterCard(letter: 'A', width: card, angle: -0.22),
                ),
                Transform.translate(
                  offset: Offset(card * 0.72, card * 0.08),
                  child: AnswerLetterCard(letter: 'C', width: card, angle: 0.22),
                ),
                AnswerLetterCard(letter: 'B', width: card, angle: 0.02),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Cercle pointillé des places, avec des chevrons dans le sens des
/// aiguilles d'une montre entre deux places.
class _ClockwiseRingPainter extends CustomPainter {
  final int count;
  final Offset center;
  final double radius;

  const _ClockwiseRingPainter({required this.count, required this.center, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final dash = Paint()
      ..color = Colors.white.withOpacity(0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    const segments = 72;
    for (var i = 0; i < segments; i += 2) {
      final a0 = i * 2 * math.pi / segments;
      final a1 = (i + 1) * 2 * math.pi / segments;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), a0, a1 - a0, false, dash);
    }
    if (count < 2) return;
    final arrow = Paint()
      ..color = TouchlyColors.yellow.withOpacity(0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var k = 0; k < count; k++) {
      // Milieu entre la place k et la suivante (sens horaire à l'écran).
      final a = -math.pi / 2 + (k + 0.5) * 2 * math.pi / count;
      final p = center + Offset(math.cos(a), math.sin(a)) * radius;
      final tangent = Offset(-math.sin(a), math.cos(a)); // sens horaire
      final normal = Offset(math.cos(a), math.sin(a));
      const s = 6.0;
      final tip = p + tangent * s;
      final path = Path()
        ..moveTo((tip - tangent * s * 1.6 + normal * s).dx, (tip - tangent * s * 1.6 + normal * s).dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo((tip - tangent * s * 1.6 - normal * s).dx, (tip - tangent * s * 1.6 - normal * s).dy);
      canvas.drawPath(path, arrow);
    }
  }

  @override
  bool shouldRepaint(_ClockwiseRingPainter old) =>
      old.count != count || old.center != center || old.radius != radius;
}
