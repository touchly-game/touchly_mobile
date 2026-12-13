import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';

/// Barre "questions disponibles" d'un thème, avec un repère à chaque
/// extension (50 % → 75 % → 100 % pour un thème de 100 questions).
class QuestionsProgressBar extends StatelessWidget {
  final ThemeProgress progress;
  final Color accent;
  final bool showLabel;
  /// Posée sur une étiquette blanche (textes foncés).
  final bool onLight;

  const QuestionsProgressBar({
    super.key,
    required this.progress,
    this.accent = TouchlyColors.yellow,
    this.showLabel = true,
    this.onLight = false,
  });

  @override
  Widget build(BuildContext context) {
    final total = progress.totalQuestions;
    final marks = <double>[
      for (var e = 0; e <= EconomyRules.maxExtensionsPerTheme; e++)
        if (total > 0) EconomyRules.availableQuestions(total, e) / total,
    ];

    final text = onLight ? TouchlyColors.ink.withOpacity(0.7) : TouchlyColors.textSub.withOpacity(0.9);
    final fill = onLight && accent == TouchlyColors.yellow ? TouchlyColors.brandYellowDeep : accent;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (showLabel)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Icon(Icons.quiz_rounded, size: 14, color: text),
            const SizedBox(width: 5),
            Text(
              '${progress.availableQuestions} / $total questions',
              style: TextStyle(color: text, fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Text(
              progress.isComplete ? 'Complet ✓' : '${(progress.ratio * 100).round()} %',
              style: TextStyle(
                fontFamily: TouchlyFonts.display,
                color: progress.isComplete ? TouchlyColors.cardGreen : (onLight ? TouchlyColors.ink : accent),
                fontSize: 13,
              ),
            ),
          ]),
        ),
      LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return SizedBox(
          height: 14,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: onLight ? TouchlyColors.ink.withOpacity(0.08) : Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: onLight ? TouchlyColors.ink : Colors.white.withOpacity(0.5), width: 1.8),
                ),
              ),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress.ratio),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Container(
                width: w * v,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [fill, Color.lerp(fill, Colors.white, 0.2)!]),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: TouchlyColors.ink, width: 1.8),
                ),
              ),
            ),
            // Repères d'extension
            for (final m in marks)
              if (m > 0 && m < 1)
                Positioned(
                  left: w * m - 1,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: TouchlyColors.ink.withOpacity(0.6)),
                ),
          ]),
        );
      }),
    ]);
  }
}
