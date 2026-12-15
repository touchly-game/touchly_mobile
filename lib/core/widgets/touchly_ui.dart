import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

// ─────────────────────────────────────────────
//  Briques d'interface partagées Touchly
// ─────────────────────────────────────────────

/// Fond Touchly : dégradé bleu → nuit + trames de points façon BD
/// dans les coins (comme l'écran d'accueil).
class TouchlyBackground extends StatelessWidget {
  final Widget child;
  const TouchlyBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(gradient: TouchlyColors.backgroundGradient),
      child: Stack(children: [
        const Positioned.fill(
          child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: HalftonePainter()))),
        ),
        Positioned.fill(child: child),
      ]),
    );
  }
}

/// Trames de points (demi-teintes BD) qui partent des coins haut-gauche
/// et bas-droit. Dessinées une seule fois.
class HalftonePainter extends CustomPainter {
  final double opacity;
  const HalftonePainter({this.opacity = 0.06});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(opacity);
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
  bool shouldRepaint(HalftonePainter old) => old.opacity != opacity;
}

/// Traits de vitesse façon BD, comme le fond des nouvelles cartes question :
/// de fins traits effilés partent des bords vers le centre sans l'atteindre
/// (plus de rayons pleins en éventail). [dark] colore la plupart des traits,
/// [light] quelques traits clairs. Le dessin est toujours le même.
class RaysPainter extends CustomPainter {
  final Color base;
  final Color light;
  final Color dark;
  final int rays; // densité : rays × 3 traits
  final double turn; // rotation 0 → 1
  final Offset center; // en fraction de la taille (0.5, 0.5 = centre)

  const RaysPainter({
    required this.base,
    required this.light,
    required this.dark,
    this.rays = 36,
    this.turn = 0,
    this.center = const Offset(0.5, 0.5),
  });

  /// Valeur pseudo-aléatoire stable entre 0 et 1.
  static double _hash(int i, int k) {
    final x = math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final c = Offset(size.width * center.dx, size.height * center.dy);
    var r = 0.0;
    for (final p in [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)]) {
      r = math.max(r, (p - c).distance);
    }
    r *= 1.02;
    final n = rays * 3;
    final step = 2 * math.pi / n;
    final rot = turn * 2 * math.pi;
    final pLight = Paint()..color = light;
    final pDark = Paint()..color = dark;
    for (var i = 0; i < n; i++) {
      // Angle, longueur et épaisseur irréguliers : l'aspect « dessiné à la main ».
      final a = i * step + (_hash(i, 1) - 0.5) * step * 0.9 + rot;
      final inner = r * (0.22 + 0.40 * _hash(i, 2));
      final w = step * (0.12 + 0.42 * _hash(i, 3));
      final path = Path()
        ..moveTo(c.dx + math.cos(a) * inner, c.dy + math.sin(a) * inner)
        ..lineTo(c.dx + math.cos(a - w / 2) * r, c.dy + math.sin(a - w / 2) * r)
        ..lineTo(c.dx + math.cos(a + w / 2) * r, c.dy + math.sin(a + w / 2) * r)
        ..close();
      canvas.drawPath(path, i % 5 == 2 ? pLight : pDark);
    }
  }

  @override
  bool shouldRepaint(RaysPainter old) =>
      old.base != base ||
      old.light != light ||
      old.dark != dark ||
      old.rays != rays ||
      old.turn != turn ||
      old.center != center;
}

/// Décoration « autocollant » : fond, contour franc, ombre pleine décalée.
BoxDecoration touchlySticker({
  Color? color,
  Gradient? gradient,
  Color border = TouchlyColors.ink,
  double borderWidth = 2.5,
  double radius = 22,
  Color shadow = TouchlyColors.ink,
  double depth = 4,
  BoxShape shape = BoxShape.rectangle,
}) {
  return BoxDecoration(
    color: gradient == null ? color : null,
    gradient: gradient,
    shape: shape,
    borderRadius: shape == BoxShape.circle ? null : BorderRadius.circular(radius),
    border: Border.all(color: border, width: borderWidth),
    boxShadow: depth <= 0 ? null : [BoxShadow(color: shadow, offset: Offset(0, depth))],
  );
}

/// Boîte transparente (remplace les boîtes blanches) : on voit le bleu du
/// fond à travers. Pas d'ombre pleine : elle se verrait par transparence.
/// Le texte posé dessus est blanc ([TouchlyColors.white] / [TouchlyColors.textSub]).
BoxDecoration touchlyGlass({
  double radius = 22,
  Color? tint,
  double opacity = 0.10,
  Color? border,
  double borderWidth = 1.8,
  BoxShape shape = BoxShape.rectangle,
}) {
  final t = tint ?? Colors.white;
  return BoxDecoration(
    color: t.withOpacity(tint == null ? opacity : opacity + 0.06),
    shape: shape,
    borderRadius: shape == BoxShape.circle ? null : BorderRadius.circular(radius),
    border: Border.all(color: border ?? t.withOpacity(tint == null ? 0.30 : 0.75), width: borderWidth),
  );
}

/// Fond des feuilles du bas : marine, coins ronds, liseré blanc.
BoxDecoration touchlySheetDecoration({Color color = TouchlyColors.surface}) => BoxDecoration(
      color: color,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      border: Border.all(color: Colors.white.withOpacity(0.85), width: 3),
    );

/// Texte avec contour (comme sur les cartes imprimées : titre « Question 1 »,
/// question et réponses en noir cerclé de blanc).
class StrokeText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Color strokeColor;
  final double strokeWidth;
  final TextAlign textAlign;
  final int? maxLines;
  final bool underline;

  const StrokeText(
    this.text, {
    super.key,
    required this.style,
    this.strokeColor = Colors.white,
    this.strokeWidth = 5,
    this.textAlign = TextAlign.center,
    this.maxLines,
    this.underline = false,
  });

  @override
  Widget build(BuildContext context) {
    final stroke = style.copyWith(
      color: null,
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round
        ..color = strokeColor,
    );
    final fill = underline
        ? style.copyWith(
            decoration: TextDecoration.underline,
            decorationColor: style.color,
            decorationThickness: 2.2,
          )
        : style;
    // « … » seulement s'il y a une limite de lignes : sans [maxLines],
    // Flutter couperait le texte dès la première ligne. Le texte s'affiche
    // donc en entier (sur plusieurs lignes si besoin).
    final overflow = maxLines == null ? null : TextOverflow.ellipsis;
    return Stack(children: [
      Text(text, textAlign: textAlign, maxLines: maxLines, overflow: overflow, style: stroke),
      Text(text, textAlign: textAlign, maxLines: maxLines, overflow: overflow, style: fill),
    ]);
  }
}

/// Carte réponse A, B ou C du jeu physique (image), avec liseré blanc.
class AnswerLetterCard extends StatelessWidget {
  final String letter; // 'A', 'B' ou 'C'
  final double width;
  final double angle;

  const AnswerLetterCard({super.key, required this.letter, this.width = 44, this.angle = 0});

  static Color colorOf(String letter) {
    switch (letter) {
      case 'A':
        return TouchlyColors.cardRed;
      case 'B':
        return TouchlyColors.cardBlue;
      default:
        return TouchlyColors.cardGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = width * 1.43;
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: width,
        height: h,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(width * 0.16),
          boxShadow: const [BoxShadow(color: Color(0x99000000), offset: Offset(0, 3))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(width * 0.13),
          child: Image.asset(
            'lib/assets/images/cards/card_${letter.toLowerCase()}.png',
            fit: BoxFit.cover,
            gaplessPlayback: true,
            semanticLabel: 'Carte $letter',
          ),
        ),
      ),
    );
  }
}

/// Petite étiquette « autocollant » (badges, compteurs…).
class StickerBadge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final Color? textColor;
  final double fontSize;
  final double angle;

  const StickerBadge({
    super.key,
    required this.label,
    this.icon,
    this.color = TouchlyColors.brandYellow,
    this.textColor,
    this.fontSize = 12,
    this.angle = 0,
  });

  @override
  Widget build(BuildContext context) {
    final fg = textColor ?? TouchlyColors.onColor(color);
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: fontSize * 0.75, vertical: fontSize * 0.3),
        decoration: touchlySticker(color: color, radius: 10, borderWidth: 2, depth: 2.5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 3, color: fg),
            SizedBox(width: fontSize * 0.3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: TouchlyFonts.display, fontSize: fontSize, color: fg, letterSpacing: 0.4),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Bouton « autocollant » qui s'enfonce quand on appuie.
class StickerButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  final Color? textColor;
  final double height;
  final bool loading;
  final bool expand;
  final ValueChanged<bool>? onPressChanged;

  const StickerButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = TouchlyColors.brandYellow,
    this.textColor,
    this.height = 56,
    this.loading = false,
    this.expand = true,
    this.onPressChanged,
  });

  @override
  State<StickerButton> createState() => _StickerButtonState();
}

class _StickerButtonState extends State<StickerButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down == v) return;
    setState(() => _down = v);
    widget.onPressChanged?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null && !widget.loading;
    final h = widget.height;
    final depth = (h * 0.085).clamp(3.0, 5.0);
    final fg = widget.textColor ?? TouchlyColors.onColor(widget.color);
    final down = _down && enabled;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled
            ? (_) {
                _set(false);
                HapticFeedback.selectionClick();
                widget.onTap!();
              }
            : null,
        onTapCancel: enabled ? () => _set(false) : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: enabled || widget.loading ? 1 : 0.45,
          child: SizedBox(
            height: h + depth,
            width: widget.expand ? double.infinity : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              margin: EdgeInsets.only(top: down ? depth : 0, bottom: down ? 0 : depth),
              padding: EdgeInsets.symmetric(horizontal: h * 0.32),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(h / 2),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(widget.color, Colors.white, 0.16)!, widget.color],
                ),
                border: Border.all(color: TouchlyColors.ink, width: 2.5),
                boxShadow: down ? null : [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, depth))],
              ),
              child: widget.loading
                  ? Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.6, color: fg),
                      ),
                    )
                  : Row(
                      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(widget.icon, color: fg, size: h * 0.36),
                          const SizedBox(width: 8),
                        ],
                        // Un libellé trop long rétrécit au lieu d'être coupé.
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: TouchlyFonts.display,
                                color: fg,
                                fontSize: (h * 0.29).clamp(13.0, 17.0),
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Effet de pression (scale) + retour haptique léger.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final ValueChanged<bool>? onPressChanged;

  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.97,
    this.onPressChanged,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down == v) return;
    setState(() => _down = v);
    widget.onPressChanged?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: onTap == null ? null : (_) => _set(true),
      onTapUp: onTap == null
          ? null
          : (_) {
              _set(false);
              HapticFeedback.selectionClick();
              onTap();
            },
      onTapCancel: onTap == null ? null : () => _set(false),
      child: AnimatedScale(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        scale: _down ? widget.pressedScale : 1,
        child: widget.child,
      ),
    );
  }
}

/// Apparition douce (fondu + glissement), une seule fois.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const FadeSlideIn({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    final total = 520 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: child),
      ),
    );
  }
}

/// Carte de base, style « autocollant » : fond marine, contour franc,
/// ombre pleine décalée. [tint] colore le contour et l'ombre.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? tint;
  final double radius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.tint,
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    final t = tint;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: t == null
              ? [const Color(0xFF26317A), TouchlyColors.surface]
              : [Color.lerp(TouchlyColors.surface, t, 0.28)!, TouchlyColors.surface],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? (t != null ? t.withOpacity(0.85) : Colors.white.withOpacity(0.22)),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: t != null ? Color.lerp(t, TouchlyColors.ink, 0.45)!.withOpacity(0.9) : const Color(0x8C000000),
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Titre de section + action optionnelle à droite.
class SectionHeader extends StatelessWidget {
  final String title;
  final int? count;
  final String? trailingLabel;
  final VoidCallback? onTrailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.count,
    this.trailingLabel,
    this.onTrailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Container(
        width: 6,
        height: 20,
        decoration: BoxDecoration(
          color: TouchlyColors.brandYellow,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: TouchlyColors.ink, width: 1.2),
        ),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: TouchlyFonts.card,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            fontSize: 17,
            shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
          ),
        ),
      ),
      if (count != null) ...[
        const SizedBox(width: 8),
        StickerBadge(label: '$count', fontSize: 11.5),
      ],
      const Spacer(),
      if (trailingLabel != null && onTrailing != null)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTrailing,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(trailingLabel!,
                  style: const TextStyle(
                      fontFamily: TouchlyFonts.display, color: TouchlyColors.yellow, fontSize: 14.5)),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, color: TouchlyColors.yellow, size: 20),
            ]),
          ),
        ),
    ]);
  }
}

/// Bouton principal jaune.
class YellowButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final double height;
  final bool loading;
  final ValueChanged<bool>? onPressChanged;

  const YellowButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.height = 56,
    this.loading = false,
    this.onPressChanged,
  });

  @override
  Widget build(BuildContext context) {
    return StickerButton(
      label: label,
      icon: icon,
      onTap: onTap,
      height: height,
      loading: loading,
      onPressChanged: onPressChanged,
    );
  }
}

/// Anneau de progression animé.
class RingProgress extends StatelessWidget {
  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Widget child;

  const RingProgress({
    super.key,
    required this.value,
    required this.size,
    required this.child,
    this.stroke = 4,
    this.color = TouchlyColors.yellow,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => CustomPaint(
        painter: _RingPainter(value: v, stroke: stroke, color: color),
        child: SizedBox.square(dimension: size, child: Center(child: child)),
      ),
      child: child,
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final double stroke;
  final Color color;
  const _RingPainter({required this.value, required this.stroke, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final r = (math.min(size.width, size.height) - stroke) / 2;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c, r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = Colors.white.withOpacity(0.10),
    );
    if (value <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.stroke != stroke || old.color != color;
}

/// Vignette d'un thème : image réseau ou emoji.
class ThemeThumb extends StatelessWidget {
  final AppTheme theme;
  final double size;
  final double radius;
  final bool dimmed;

  const ThemeThumb({
    super.key,
    required this.theme,
    this.size = 52,
    this.radius = 16,
    this.dimmed = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = theme.accentColor ?? TouchlyColors.accentFor(theme.name);
    final emoji = Text(theme.emoji, style: TextStyle(fontSize: size * 0.5));
    return Opacity(
      opacity: dimmed ? 0.55 : 1,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [accent, Color.lerp(accent, TouchlyColors.ink, 0.35)!],
          ),
          border: Border.all(color: Colors.white.withOpacity(0.9), width: size >= 44 ? 2.5 : 2),
          boxShadow: const [BoxShadow(color: Color(0x8C000000), offset: Offset(0, 3))],
        ),
        child: theme.imageUrl != null
            ? Image.network(theme.imageUrl!,
                fit: BoxFit.cover, errorBuilder: (_, __, ___) => Center(child: emoji))
            : Center(child: emoji),
      ),
    );
  }
}

/// Bouton retour rond.
class TouchlyBackButton extends StatelessWidget {
  final VoidCallback? onTap;
  const TouchlyBackButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap ?? () => Navigator.maybePop(context),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: TouchlyColors.ink.withOpacity(0.35),
          border: Border.all(color: Colors.white.withOpacity(0.85), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x8C000000), offset: Offset(0, 3))],
        ),
        child: const Icon(Icons.arrow_back_rounded, color: TouchlyColors.white, size: 21),
      ),
    );
  }
}

/// Snackbar Touchly : étiquette bleu nuit (ou rouge en cas d'erreur).
void showTouchlySnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? Icons.error_rounded : Icons.check_circle_rounded,
            color: error ? Colors.white : TouchlyColors.cardGreen, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(message,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ),
      ]),
      backgroundColor: error ? TouchlyColors.brandRed : TouchlyColors.surface,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.white.withOpacity(0.6), width: 2),
      ),
      margin: EdgeInsets.fromLTRB(
        math.max(16, (MediaQuery.sizeOf(context).width - 560) / 2),
        16,
        math.max(16, (MediaQuery.sizeOf(context).width - 560) / 2),
        16,
      ),
      duration: const Duration(seconds: 3),
    ));
}


// ─────────────────────────────────────────────
//  Responsive : téléphones, tablettes, fenêtres redimensionnées
// ─────────────────────────────────────────────

/// Points de rupture, en largeur logique (dp / points).
class TouchlyBreakpoints {
  TouchlyBreakpoints._();

  /// À partir de 600 de petit côté : tablette (règle Android et iPad).
  static const double tablet = 600;

  /// Petit côté de l'écran (ne dépend pas de l'orientation).
  static bool isTablet(BuildContext context) => MediaQuery.sizeOf(context).shortestSide >= tablet;

  /// Largeurs de contenu conseillées.
  static const double form = 520; // connexion, inscription…
  static const double reading = 640; // réglages, fin de partie…
  static const double content = 720; // listes, accueil, championnats…
  static const double wide = 1180; // écran de jeu en paysage
}

/// Garde le contenu à une largeur confortable et centré sur les grands
/// écrans. Sur téléphone (écran plus étroit que [maxWidth]), ne change rien.
class ResponsiveWidth extends StatelessWidget {
  final double maxWidth;
  final Widget child;

  const ResponsiveWidth({super.key, this.maxWidth = TouchlyBreakpoints.content, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (!c.maxWidth.isFinite || c.maxWidth <= maxWidth) return child;
      return Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: math.min(c.maxWidth, maxWidth),
          height: c.maxHeight.isFinite ? c.maxHeight : null,
          child: child,
        ),
      );
    });
  }
}

/// Marges latérales qui centrent une liste défilante sur grand écran,
/// tout en gardant le défilement sur toute la largeur.
EdgeInsets touchlyCenteredPadding(
  BuildContext context, {
  double maxWidth = TouchlyBreakpoints.content,
  double horizontal = 16,
  double top = 0,
  double bottom = 0,
}) {
  final w = MediaQuery.sizeOf(context).width;
  final side = math.max(horizontal, (w - maxWidth) / 2);
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}
