import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';

// ─────────────────────────────────────────────
//  Briques d'interface partagées Touchly
// ─────────────────────────────────────────────

/// Fond dégradé bleu Touchly + halos décoratifs.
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
        Positioned(
          top: -70, right: -50,
          child: _Blob(size: 240, color: TouchlyColors.yellow.withOpacity(0.08)),
        ),
        Positioned(
          bottom: 120, left: -70,
          child: _Blob(size: 200, color: TouchlyColors.bgLight.withOpacity(0.14)),
        ),
        Positioned.fill(child: child),
      ]),
    );
  }
}

class _Blob extends StatelessWidget {
  final double size;
  final Color color;
  const _Blob({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
      );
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

/// Carte "verre" de base.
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
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: tint == null
              ? [Colors.white.withOpacity(0.10), Colors.white.withOpacity(0.04)]
              : [tint!.withOpacity(0.18), Colors.white.withOpacity(0.04)],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? Colors.white.withOpacity(0.10)),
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
      Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: TouchlyColors.textSub, fontSize: 11.5,
          fontWeight: FontWeight.w800, letterSpacing: 1.8,
        ),
      ),
      if (count != null) ...[
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text('$count',
              style: const TextStyle(
                  color: TouchlyColors.textSub, fontSize: 11, fontWeight: FontWeight.w800)),
        ),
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
                      color: TouchlyColors.yellow, fontSize: 12.5, fontWeight: FontWeight.w800)),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, color: TouchlyColors.yellow, size: 18),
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
    final enabled = onTap != null && !loading;
    return Pressable(
      onTap: enabled ? onTap : null,
      onPressChanged: onPressChanged,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: enabled || loading ? 1 : 0.45,
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [TouchlyColors.yellow, TouchlyColors.yellowDeep],
            ),
            borderRadius: BorderRadius.circular(height * 0.32),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: TouchlyColors.yellow.withOpacity(0.38),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: loading
              ? const Center(
                  child: SizedBox(
                    width: 22, height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: TouchlyColors.navy),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                          shape: BoxShape.circle, color: TouchlyColors.navy),
                      child: Icon(icon, color: TouchlyColors.yellow, size: 17),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: TouchlyColors.navy, fontSize: 15.5, fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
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
            colors: [accent.withOpacity(0.45), accent.withOpacity(0.15)],
          ),
          border: Border.all(color: accent.withOpacity(0.5)),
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
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: const Icon(Icons.arrow_back_ios_new_rounded, color: TouchlyColors.white, size: 17),
      ),
    );
  }
}

/// Snackbar Touchly.
void showTouchlySnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message,
          style: TextStyle(
              color: error ? TouchlyColors.error : TouchlyColors.white,
              fontWeight: FontWeight.w600)),
      backgroundColor: error ? const Color(0xFF3A1230) : TouchlyColors.surface,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 3),
    ));
}
