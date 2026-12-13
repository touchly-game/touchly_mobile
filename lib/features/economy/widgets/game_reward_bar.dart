import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/features/economy/economy_rules.dart';

/// Progression de la partie et points gagnés.
/// - Partie classique : paliers (50 % → +25 pts, 75 % → +35 pts, 100 % → +50 pts).
/// - Touchly Mix ([proportional]) : points proportionnels aux questions jouées.
class GameRewardBar extends StatelessWidget {
  /// Questions déjà jouées (manche en cours non comprise).
  final int played;

  /// Nombre de questions prévues pour la partie.
  final int target;

  /// Affiche la ligne d'explication sous la barre.
  final bool showCaption;

  /// Touchly Mix : gain proportionnel (pas de paliers).
  final bool proportional;

  const GameRewardBar({
    super.key,
    required this.played,
    required this.target,
    this.showCaption = true,
    this.proportional = false,
  });

  @override
  Widget build(BuildContext context) {
    final safeTarget = target <= 0 ? 1 : target;
    final ratio = (played / safeTarget).clamp(0.0, 1.0);
    if (proportional) return _buildProportional(ratio, safeTarget);
    final earned = EconomyRules.pointsFor(played, safeTarget);
    final next = EconomyRules.nextTier(played, safeTarget);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 34,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return Stack(clipBehavior: Clip.none, children: [
            // Rail
            Positioned(
              left: 0, right: 0, top: 13,
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: TouchlyColors.ink.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white.withOpacity(0.55), width: 1.5),
                ),
              ),
            ),
            // Remplissage
            Positioned(
              left: 0, top: 13,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: ratio),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Container(
                  width: w * v,
                  height: 8,
                  decoration: BoxDecoration(
                    color: TouchlyColors.yellow,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: TouchlyColors.ink, width: 1.5),
                  ),
                ),
              ),
            ),
            // Paliers
            for (final tier in EconomyRules.tiers)
              Positioned(
                left: (w * tier.percent / 100).clamp(17.0, w - 17) - 17,
                top: 0,
                child: _TierMarker(
                  tier: tier,
                  reached: played * 100 >= safeTarget * tier.percent,
                ),
              ),
          ]);
        }),
      ),
      if (showCaption) ...[
        const SizedBox(height: 6),
        Text(
          next == null
              ? 'Partie complète : +${EconomyRules.pointsFullGame} pts !'
              : '${earned > 0 ? 'Gain actuel : +$earned pts · ' : ''}'
                  'Palier ${next.percent} % dans '
                  '${EconomyRules.questionsForTier(next, safeTarget) - played} question(s) → +${next.points} pts',
          style: TextStyle(
            color: TouchlyColors.textSub.withOpacity(0.9),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ]);
  }
}

extension on GameRewardBar {
  Widget _buildProportional(double ratio, int safeTarget) {
    final earned = EconomyRules.mixPointsFor(played, safeTarget);
    final complete = played >= safeTarget;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 34,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0, right: 0, top: 13,
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: TouchlyColors.ink.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white.withOpacity(0.55), width: 1.5),
                ),
              ),
            ),
            Positioned(
              left: 0, top: 13,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: ratio),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Container(
                  width: w * v,
                  height: 8,
                  decoration: BoxDecoration(
                    color: TouchlyColors.yellow,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: TouchlyColors.ink, width: 1.5),
                  ),
                ),
              ),
            ),
            // Gain actuel, qui suit la progression
            Positioned(
              left: (w * ratio).clamp(17.0, w - 17) - 17,
              top: 0,
              child: _TierMarker(tier: RewardTier(percent: 0, points: earned), reached: earned > 0),
            ),
          ]);
        }),
      ),
      if (showCaption) ...[
        const SizedBox(height: 6),
        Text(
          complete
              ? 'Partie complète : +${EconomyRules.pointsFullGame} pts !'
              : 'Gain actuel : +$earned pts · $played/$safeTarget questions · '
                  '+${EconomyRules.pointsFullGame} pts si toutes sont jouées',
          style: TextStyle(
            color: TouchlyColors.textSub.withOpacity(0.9),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ]);
  }
}

class _TierMarker extends StatelessWidget {
  final RewardTier tier;
  final bool reached;
  const _TierMarker({required this.tier, required this.reached});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: reached ? TouchlyColors.yellow : Colors.white,
        border: Border.all(color: TouchlyColors.ink, width: 2),
        boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
      ),
      child: Center(
        child: Text(
          '+${tier.points}',
          style: TextStyle(
            fontFamily: TouchlyFonts.display,
            color: reached ? TouchlyColors.ink : TouchlyColors.ink.withOpacity(0.5),
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
