import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';

/// Barre "questions disponibles" d'un thème, avec un repère à chaque
/// extension (50 % → 75 % → 100 % pour un thème de 100 questions).
class QuestionsProgressBar extends StatelessWidget {
  final ThemeProgress progress;
  final Color accent;
  final bool showLabel;

  const QuestionsProgressBar({
    super.key,
    required this.progress,
    this.accent = TouchlyColors.yellow,
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    final total = progress.totalQuestions;
    final marks = <double>[
      for (var e = 0; e <= EconomyRules.maxExtensionsPerTheme; e++)
        if (total > 0) EconomyRules.availableQuestions(total, e) / total,
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (showLabel)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Icon(Icons.quiz_rounded, size: 13, color: TouchlyColors.textSub.withOpacity(0.85)),
            const SizedBox(width: 5),
            Text(
              '${progress.availableQuestions} / $total questions',
              style: TextStyle(
                color: TouchlyColors.textSub.withOpacity(0.9),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              progress.isComplete ? 'Complet ✓' : '${(progress.ratio * 100).round()} %',
              style: TextStyle(
                color: progress.isComplete ? TouchlyColors.success : accent,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ]),
        ),
      LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return SizedBox(
          height: 10,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(6),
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
                  gradient: LinearGradient(colors: [accent, Color.lerp(accent, Colors.white, 0.25)!]),
                  borderRadius: BorderRadius.circular(6),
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
                  child: Container(width: 2, color: TouchlyColors.bgDeep.withOpacity(0.7)),
                ),
          ]),
        );
      }),
    ]);
  }
}
