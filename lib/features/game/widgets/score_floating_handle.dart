import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/features/game/models/game_player.dart';
import 'package:touchly/core/theme/touchly_colors.dart';

import 'package:touchly/features/game/controllers/game_session_controller.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/game/widgets/steal_throw_sheet.dart';

/// Badge flottant à placer dans un Stack (ex: en bas à droite de
/// l'écran de jeu). Toujours visible, toujours cliquable, ouvre la
/// fiche de score complète en bottom sheet.
class ScoreFloatingHandle extends StatelessWidget {
  final GameSessionController controller;

  /// Voix de l'appli, pour le « 3, 2, 1, GO ! » d'un Vol de point.
  final ValueChanged<String>? announce;

  const ScoreFloatingHandle({super.key, required this.controller, this.announce});

  void _open(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ScoreSheet(controller: controller, announce: announce),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final players = controller.players;
        final leader = players.isEmpty
            ? null
            : players.reduce((a, b) => a.points >= b.points ? a : b);
        return GestureDetector(
          onTap: () => _open(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: touchlySticker(color: TouchlyColors.yellow, radius: 22, depth: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.leaderboard_rounded, color: TouchlyColors.ink, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  leader == null || leader.points == 0 ? 'Scores' : '${leader.name} en tête',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 15),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.keyboard_arrow_up_rounded, color: TouchlyColors.ink, size: 18),
            ]),
          ),
        );
      },
    );
  }
}

class _ScoreSheet extends StatelessWidget {
  final GameSessionController controller;
  final ValueChanged<String>? announce;
  const _ScoreSheet({required this.controller, this.announce});

  /// Vol de point gardé : le joueur choisit l'adversaire, l'appli donne le
  /// GO, il lance sa main, puis on indique s'il a réussi ou raté.
  Future<void> _steal(BuildContext context, GamePlayer thief) async {
    HapticFeedback.selectionClick();
    final victim = await showModalBottomSheet<GamePlayer>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _StealPicker(thief: thief, targets: controller.stealTargets(thief.id)),
    );
    if (victim == null || !context.mounted) return;
    final hit = await showStealThrowSheet(context, thief: thief, victim: victim, announce: announce);
    if (hit == null || !context.mounted) return; // annulé : la carte est gardée
    if (!controller.stealPoint(thief.id, victim.id, hit: hit)) return;
    showTouchlySnack(
      context,
      hit ? '🟣 ${thief.name} vole un point à ${victim.name} !' : '🟣 Raté ! ${thief.name} perd sa carte Vol de point.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.35,
      maxChildSize: 0.9,
      builder: (context, scrollController) => Container(
        decoration: touchlySheetDecoration(),
        child: Column(children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Row(children: [
              Text('🏆', style: TextStyle(fontSize: 20)),
              SizedBox(width: 8),
              Text('Tableau des scores',
                  style: TextStyle(fontFamily: TouchlyFonts.card,
                      color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900, shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
            ]),
          ),
          Expanded(
            // Se met à jour tout de suite après un vol de point.
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final sorted = [...controller.players]..sort((a, b) => b.points.compareTo(a.points));
                return ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: sorted.length,
                  itemBuilder: (context, i) => _ScoreRow(
                    rank: i + 1,
                    player: sorted[i],
                    onSteal: sorted[i].steals > 0 && !sorted[i].isEliminated
                        ? () => _steal(context, sorted[i])
                        : null,
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  final int rank;
  final GamePlayer player;

  /// Le joueur garde une carte Vol de point : bouton pour la jouer.
  final VoidCallback? onSteal;
  const _ScoreRow({required this.rank, required this.player, this.onSteal});

  @override
  Widget build(BuildContext context) {
    final eliminated = player.isEliminated;
    final leader = rank == 1 && !eliminated && player.points > 0;
    return Opacity(
      opacity: eliminated ? 0.55 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: leader
            ? touchlyGlass(radius: 18, tint: TouchlyColors.yellow, opacity: 0.10)
            : touchlyGlass(radius: 18),
        child: Column(children: [
          Row(children: [
            SizedBox(
              width: 26,
              child: Text(
                rank == 1 && !eliminated ? '👑' : '#$rank',
                style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.textSub, fontSize: 15),
              ),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  player.name,
                  style: TextStyle(
                    fontFamily: TouchlyFonts.card,
                    color: TouchlyColors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    decoration: eliminated ? TextDecoration.lineThrough : null,
                    decorationColor: TouchlyColors.white,
                    shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 1.5))],
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _Dots(count: player.points, total: 5, color: TouchlyColors.correct),
                  _BombIcons(count: player.bombs),
                  if (eliminated)
                    const Text('💀 Éliminé',
                        style: TextStyle(color: TouchlyColors.error, fontSize: 10.5, fontWeight: FontWeight.w800))
                  else if (player.chances > 0)
                    const Text('🍀 Chance',
                        style: TextStyle(color: TouchlyColors.cardGreen, fontSize: 11, fontWeight: FontWeight.w800))
                  else if (player.steals > 0)
                    const Text('🟣 Vol de point',
                        style: TextStyle(color: Color(0xFFC9A6F2), fontSize: 11, fontWeight: FontWeight.w800)),
                ]),
              ]),
            ),
          ]),
          if (onSteal != null) ...[
            const SizedBox(height: 10),
            StickerButton(
              label: 'Voler un point',
              icon: Icons.back_hand_rounded,
              color: TouchlyColors.cardViolet,
              textColor: Colors.white,
              height: 44,
              onTap: onSteal,
            ),
          ],
        ]),
      ),
    );
  }
}

/// Choix de l'adversaire à qui voler un point (ceux qui en ont).
class _StealPicker extends StatelessWidget {
  final GamePlayer thief;
  final List<GamePlayer> targets;
  const _StealPicker({required this.thief, required this.targets});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: touchlySheetDecoration(),
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Text('🟣', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${thief.name} vole un point à…',
                  style: const TextStyle(
                      fontFamily: TouchlyFonts.card,
                      color: TouchlyColors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
            ),
          ]),
          const SizedBox(height: 14),
          if (targets.isEmpty)
            Text(
              'Personne n\'a encore de point : ${thief.name} garde sa carte pour plus tard.',
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13.5, height: 1.35),
            )
          else
            for (final t in targets)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Pressable(
                  onTap: () => Navigator.pop(context, t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: touchlyGlass(radius: 16),
                    child: Row(children: [
                      Expanded(
                        child: Text(t.name,
                            style: const TextStyle(
                                fontFamily: TouchlyFonts.card,
                                color: TouchlyColors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800)),
                      ),
                      Text('⭐ ${t.points} pt${t.points > 1 ? 's' : ''}',
                          style: const TextStyle(
                              fontFamily: TouchlyFonts.display, color: TouchlyColors.yellow, fontSize: 14)),
                      const SizedBox(width: 8),
                      const Icon(Icons.chevron_right_rounded, color: TouchlyColors.textSub),
                    ]),
                  ),
                ),
              ),
        ]),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final int count, total;
  final Color color;
  const _Dots({required this.count, required this.total, required this.color});

  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(
      total,
          (i) => Container(
        margin: const EdgeInsets.only(right: 3),
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: i < count ? color : Colors.white.withOpacity(0.12),
          border: Border.all(color: i < count ? TouchlyColors.ink : Colors.white.withOpacity(0.5), width: 1.3),
        ),
      ),
    ),
  );
}

class _BombIcons extends StatelessWidget {
  final int count;
  const _BombIcons({required this.count});

  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(
      3,
          (i) => Padding(
        padding: const EdgeInsets.only(right: 2),
        child: Text(i < count ? '💣' : '⚪', style: const TextStyle(fontSize: 10)),
      ),
    ),
  );
}