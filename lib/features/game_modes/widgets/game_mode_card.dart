import 'package:flutter/material.dart';
import 'package:touchly/core/models/game_mode.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

class GameModeCard extends StatefulWidget {
  final GameMode mode;
  final VoidCallback onTap;
  const GameModeCard({super.key, required this.mode, required this.onTap});

  @override
  State<GameModeCard> createState() => _GameModeCardState();
}

class _GameModeCardState extends State<GameModeCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _pressScale;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    );
    _pressScale = Tween<double>(begin: 1.0, end: 0.97)
        .animate(CurvedAnimation(parent: _pressCtrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    final featured = mode.isFeatured;

    return ScaleTransition(
      scale: _pressScale,
      child: GestureDetector(
        onTapDown: (_) => _pressCtrl.forward(),
        onTapUp: (_) { _pressCtrl.reverse(); widget.onTap(); },
        onTapCancel: () => _pressCtrl.reverse(),
        child: Hero(
          tag: 'game_mode_${mode.id}',
          child: Material(
            color: Colors.transparent,
            // Carte du jeu : liseré blanc, rayons BD de la couleur du mode
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [BoxShadow(color: Color.lerp(mode.accentDeep, TouchlyColors.ink, 0.4)!, offset: const Offset(0, 6))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: CustomPaint(
                  painter: RaysPainter(
                    base: mode.accent,
                    light: Color.lerp(mode.accent, Colors.white, 0.2)!,
                    dark: Color.lerp(mode.accent, mode.accentDeep, 0.35)!,
                    center: const Offset(0.12, 0.5),
                    rays: 30,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(featured ? 18 : 15),
                    child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: featured ? 66 : 56,
                    height: featured ? 66 : 56,
                    decoration: touchlyGlass(shape: BoxShape.circle, opacity: 0.22, borderWidth: 2.5, border: Colors.white.withOpacity(0.75)),
                    child: Center(
                      child: Text(mode.emoji, style: TextStyle(fontSize: featured ? 30 : 26)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (featured)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: const StickerBadge(
                                label: '⭐ RECOMMANDÉ',
                                color: TouchlyColors.ink,
                                textColor: TouchlyColors.yellow,
                                fontSize: 10.5,
                                angle: -0.03),
                          ),
                        Text(mode.name,
                            style: TextStyle(
                                fontFamily: TouchlyFonts.card,
                                color: TouchlyColors.onColor(mode.accent),
                                fontSize: featured ? 20 : 17,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(mode.tagline,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: TouchlyColors.onColor(mode.accent),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                height: 1.35)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded,
                      color: TouchlyColors.onColor(mode.accent), size: 28),
                ],
              ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}