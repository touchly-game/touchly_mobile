import 'package:flutter/material.dart';
import 'package:touchly/features/game/models/game_player.dart';
import 'package:touchly/core/theme/touchly_colors.dart';

import 'package:touchly/features/game/controllers/game_session_controller.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

/// Badge flottant à placer dans un Stack (ex: en bas à droite de
/// l'écran de jeu). Toujours visible, toujours cliquable, ouvre la
/// fiche de score complète en bottom sheet.
class ScoreFloatingHandle extends StatelessWidget {
  final GameSessionController controller;
  const ScoreFloatingHandle({super.key, required this.controller});

  void _open(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ScoreSheet(controller: controller),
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
              Text(
                leader == null || leader.points == 0 ? 'Scores' : '${leader.name} en tête',
                style: const TextStyle(
                    fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 15),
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
  const _ScoreSheet({required this.controller});

  @override
  Widget build(BuildContext context) {
    final sorted = [...controller.players]..sort((a, b) => b.points.compareTo(a.points));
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
                      color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: sorted.length,
              itemBuilder: (context, i) => _ScoreRow(rank: i + 1, player: sorted[i]),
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
  const _ScoreRow({required this.rank, required this.player});

  @override
  Widget build(BuildContext context) {
    final eliminated = player.isEliminated;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: touchlySticker(
        color: eliminated
            ? Colors.white.withOpacity(0.55)
            : (rank == 1 ? const Color(0xFFFFF6CC) : Colors.white),
        radius: 18,
        depth: eliminated ? 1.5 : 3.5,
      ),
      child: Row(children: [
        SizedBox(
          width: 26,
          child: Text(
            rank == 1 && !eliminated ? '👑' : '#$rank',
            style: TextStyle(
                fontFamily: TouchlyFonts.display,
                color: TouchlyColors.ink.withOpacity(eliminated ? 0.4 : 0.8),
                fontSize: 15),
          ),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              player.name,
              style: TextStyle(
                fontFamily: TouchlyFonts.card,
                color: eliminated ? TouchlyColors.ink.withOpacity(0.45) : TouchlyColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                decoration: eliminated ? TextDecoration.lineThrough : null,
              ),
            ),
            const SizedBox(height: 4),
            Row(children: [
              _Dots(count: player.points, total: 5, color: TouchlyColors.correct),
              const SizedBox(width: 10),
              _BombIcons(count: player.bombs),
              if (eliminated) ...[
                const SizedBox(width: 8),
                const Text('💀 Éliminé',
                    style: TextStyle(
                        color: TouchlyColors.danger, fontSize: 10.5, fontWeight: FontWeight.w800)),
              ] else if (player.chances > 0) ...[
                const SizedBox(width: 8),
                Text('🍀 ${player.chances} Chance${player.chances > 1 ? 's' : ''}',
                    style: const TextStyle(
                        color: TouchlyColors.cardGreenDeep, fontSize: 11, fontWeight: FontWeight.w700)),
              ],
            ]),
          ]),
        ),
      ]),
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
          color: i < count ? color : TouchlyColors.ink.withOpacity(0.1),
          border: Border.all(color: TouchlyColors.ink, width: 1.3),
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