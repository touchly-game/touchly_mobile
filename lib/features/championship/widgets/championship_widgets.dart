import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/championship_rules.dart';
import 'package:touchly/features/championship/models/championship.dart';

// ─────────────────────────────────────────────
//  Identité visuelle
// ─────────────────────────────────────────────

class ChampionshipStyle {
  ChampionshipStyle._();

  static const List<Color> palette = [
    TouchlyColors.yellow,
    TouchlyColors.orange,
    TouchlyColors.danger,
    TouchlyColors.answerC,
    TouchlyColors.violet,
    TouchlyColors.answerA,
    TouchlyColors.cyan,
    TouchlyColors.emerald,
  ];

  static const List<String> emojis = [
    '🏆', '👑', '🔥', '⚡', '🦁', '🐺', '🍻', '🎯',
    '🚀', '💎', '🌟', '🧠', '🎲', '🥇', '🛋️', '🍕',
  ];

  static const List<String> nameIdeas = [
    'Les Invincibles',
    'Team Apéro',
    'Les Champions du Dimanche',
    'La Ligue des Légendes',
    'Les Intouchables',
    'Les Génies du Canapé',
  ];

  static Color accent(int index) => palette[index.abs() % palette.length];

  static LinearGradient cardGradient(int index) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent(index).withOpacity(0.42), TouchlyColors.bgDark.withOpacity(0.55)],
      );

  static Color playerColor(int position) =>
      TouchlyColors.avatarPalette[position % TouchlyColors.avatarPalette.length];
}

const _months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];

/// "24 nov. 2026"
String formatChampionshipDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "24 nov. · 21:42"
String formatChampionshipDateTime(DateTime d) =>
    '${d.day} ${_months[d.month - 1]} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _pts(num v) => '${ChampionshipRules.formatPoints(v)} pts';

/// Blason du championnat : emoji choisi sur un fond à sa couleur.
class ChampionshipCrest extends StatelessWidget {
  final String emoji;
  final int colorIndex;
  final double size;
  const ChampionshipCrest({super.key, required this.emoji, required this.colorIndex, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final accent = ChampionshipStyle.accent(colorIndex);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.32),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent, Color.lerp(accent, TouchlyColors.navy, 0.55)!],
        ),
        border: Border.all(color: Colors.white.withOpacity(0.75), width: size > 48 ? 2 : 1.5),
        boxShadow: [BoxShadow(color: accent.withOpacity(0.45), blurRadius: size * 0.35, offset: Offset(0, size * 0.08))],
      ),
      child: Center(child: Text(emoji, style: TextStyle(fontSize: size * 0.5))),
    );
  }
}

/// Multiplicateur "x1.3". [highlight] le fait légèrement pulser.
class MultiplierChip extends StatefulWidget {
  final int tenths;
  final bool highlight;
  final bool large;
  final String? prefix;
  const MultiplierChip({super.key, required this.tenths, this.highlight = false, this.large = false, this.prefix});

  @override
  State<MultiplierChip> createState() => _MultiplierChipState();
}

class _MultiplierChipState extends State<MultiplierChip> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void initState() {
    super.initState();
    if (widget.highlight) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant MultiplierChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlight && !_pulse.isAnimating) _pulse.repeat(reverse: true);
    if (!widget.highlight && _pulse.isAnimating) _pulse.stop();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = '${widget.prefix ?? ''}${ChampionshipRules.formatMultiplier(widget.tenths)}';
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) => Container(
        padding: EdgeInsets.symmetric(horizontal: widget.large ? 14 : 9, vertical: widget.large ? 7 : 4),
        decoration: BoxDecoration(
          gradient: TouchlyColors.primaryButtonGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: TouchlyColors.yellow.withOpacity(widget.highlight ? 0.25 + 0.35 * _pulse.value : 0.25),
              blurRadius: widget.highlight ? 10 + 10 * _pulse.value : 8,
            ),
          ],
        ),
        child: child,
      ),
      child: Text(label,
          style: TextStyle(
              color: TouchlyColors.navy,
              fontSize: widget.large ? 18 : 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4)),
    );
  }
}

class ChampionshipStatusChip extends StatelessWidget {
  final bool finished;
  const ChampionshipStatusChip({super.key, required this.finished});

  @override
  Widget build(BuildContext context) {
    final color = finished ? TouchlyColors.textSub : TouchlyColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(finished ? 'Terminé' : 'En cours',
            style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w900)),
      ]),
    );
  }
}

/// Avatar rond avec l'initiale du joueur.
class ChampionshipAvatar extends StatelessWidget {
  final String name;
  final int position;
  final double size;
  final bool dimmed;
  const ChampionshipAvatar({super.key, required this.name, required this.position, this.size = 36, this.dimmed = false});

  @override
  Widget build(BuildContext context) {
    final color = ChampionshipStyle.playerColor(position);
    return Opacity(
      opacity: dimmed ? 0.4 : 1,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withOpacity(0.22),
          border: Border.all(color: color.withOpacity(0.65), width: 1.5),
        ),
        child: Center(
          child: Text(name.isNotEmpty ? name.characters.first.toUpperCase() : '?',
              style: TextStyle(color: color, fontSize: size * 0.42, fontWeight: FontWeight.w900)),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Progression : paliers
// ─────────────────────────────────────────────

class MilestoneStrip extends StatelessWidget {
  final int roundsPlayed;
  final Color accent;
  const MilestoneStrip({super.key, required this.roundsPlayed, required this.accent});

  @override
  Widget build(BuildContext context) {
    final current = ChampionshipRules.milestoneFor(roundsPlayed);
    final next = ChampionshipRules.nextMilestone(roundsPlayed);
    final from = current?.rounds ?? 0;
    final progress = next == null ? 1.0 : (roundsPlayed - from) / (next.rounds - from);
    final left = next == null ? 0 : next.rounds - roundsPlayed;

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: TouchlyColors.yellow.withOpacity(current == null ? 0.06 : 0.16),
            border: Border.all(color: TouchlyColors.yellow.withOpacity(current == null ? 0.2 : 0.6)),
          ),
          child: Center(child: Text(current?.emoji ?? '🏁', style: const TextStyle(fontSize: 19))),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(current == null ? 'Prêt pour le coup d\'envoi' : 'Palier « ${current.title} »',
                style: const TextStyle(color: TouchlyColors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress.clamp(0, 1).toDouble()),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 6,
                  backgroundColor: Colors.white.withOpacity(0.08),
                  valueColor: AlwaysStoppedAnimation(TouchlyColors.yellow.withOpacity(0.9)),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              next == null
                  ? 'Tous les paliers sont atteints. Respect !'
                  : 'Encore $left manche${left > 1 ? 's' : ''} avant ${next.emoji} « ${next.title} »',
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  Classement
// ─────────────────────────────────────────────

String _medal(int rank) => switch (rank) { 1 => '🥇', 2 => '🥈', 3 => '🥉', _ => '' };

/// Podium des 3 premiers.
class ChampionshipPodium extends StatelessWidget {
  final List<PlayerStanding> standings;
  final Color accent;
  const ChampionshipPodium({super.key, required this.standings, required this.accent});

  @override
  Widget build(BuildContext context) {
    final top = standings.take(3).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    // Ordre visuel : 2e · 1er · 3e
    final order = [if (top.length > 1) top[1], top[0], if (top.length > 2) top[2]];
    const heights = {1: 92.0, 2: 68.0, 3: 52.0};

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final s in order)
          Expanded(
            child: FadeSlideIn(
              delayMs: s.rank == 1 ? 120 : 0,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (s.rank == 1) const Text('👑', style: TextStyle(fontSize: 20)),
                ChampionshipAvatar(name: s.player.name, position: s.player.position, size: s.rank == 1 ? 50 : 40),
                const SizedBox(height: 6),
                Text(s.player.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: TouchlyColors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                Text(_pts(s.points),
                    style: TextStyle(
                        color: s.rank == 1 ? TouchlyColors.yellow : TouchlyColors.textSub,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: heights[s.rank] ?? 44),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutBack,
                  builder: (context, h, _) => Container(
                    height: math.max(0, h),
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: s.rank == 1
                            ? [TouchlyColors.yellow, TouchlyColors.yellowDeep.withOpacity(0.55)]
                            : [accent.withOpacity(0.55), accent.withOpacity(0.15)],
                      ),
                    ),
                    child: Center(
                      child: Text(_medal(s.rank).isEmpty ? '${s.rank}' : _medal(s.rank),
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TouchlyColors.navy)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}

/// Ligne du classement général.
class StandingTile extends StatelessWidget {
  final PlayerStanding standing;
  final bool highlight;
  const StandingTile({super.key, required this.standing, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final s = standing;
    final medal = _medal(s.rank);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: highlight ? TouchlyColors.yellow.withOpacity(0.10) : Colors.white.withOpacity(0.05),
        border: Border.all(color: highlight ? TouchlyColors.yellow.withOpacity(0.45) : Colors.white.withOpacity(0.08)),
      ),
      child: Row(children: [
        SizedBox(
          width: 28,
          child: Text(medal.isEmpty ? '${s.rank}' : medal,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: TouchlyColors.textSub, fontSize: medal.isEmpty ? 15 : 19, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: 8),
        ChampionshipAvatar(name: s.player.name, position: s.player.position, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.player.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
            Text(
              '${s.roundsPlayed} manche${s.roundsPlayed > 1 ? 's' : ''}'
              '${s.wins > 0 ? ' · ${s.wins} victoire${s.wins > 1 ? 's' : ''} 👑' : ''}',
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ]),
        ),
        Text(_pts(s.points),
            style: TextStyle(
                color: s.rank == 1 ? TouchlyColors.yellow : TouchlyColors.white,
                fontSize: 15,
                fontWeight: FontWeight.w900)),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  Historique
// ─────────────────────────────────────────────

/// Évolution du score de l'équipe, manche après manche.
class ScoreHistoryChart extends StatelessWidget {
  final List<ChampionshipRound> rounds;
  final Color accent;
  final ValueChanged<ChampionshipRound>? onTap;
  const ScoreHistoryChart({super.key, required this.rounds, required this.accent, this.onTap});

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty) return const SizedBox.shrink();
    final shown = rounds.length > 10 ? rounds.sublist(rounds.length - 10) : rounds;
    final maxScore = shown.map((r) => r.weightedTeamScore).fold<int>(1, math.max);

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(rounds.length > 10 ? 'ÉVOLUTION · 10 DERNIÈRES MANCHES' : 'ÉVOLUTION DU SCORE D\'ÉQUIPE',
            style: const TextStyle(
                color: TouchlyColors.textSub, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
        const SizedBox(height: 12),
        SizedBox(
          height: 132,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < shown.length; i++)
              Expanded(
                child: GestureDetector(
                  onTap: onTap == null ? null : () => onTap!(shown[i]),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text(ChampionshipRules.formatPoints(shown[i].weightedTeamScore),
                          maxLines: 1,
                          overflow: TextOverflow.visible,
                          softWrap: false,
                          style: const TextStyle(color: TouchlyColors.white, fontSize: 8.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: shown[i].weightedTeamScore / maxScore),
                        duration: Duration(milliseconds: 600 + 70 * i),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => Container(
                          height: math.max(4, 74 * v),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: i == shown.length - 1
                                  ? [TouchlyColors.yellow, TouchlyColors.yellowDeep]
                                  : [accent, accent.withOpacity(0.35)],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text('M${shown[i].roundNumber}',
                          style: const TextStyle(color: TouchlyColors.textSub, fontSize: 9.5, fontWeight: FontWeight.w800)),
                      Text(shown[i].multiplierLabel,
                          style: TextStyle(
                              color: TouchlyColors.yellow.withOpacity(0.8), fontSize: 8.5, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Une manche dans l'historique.
class RoundHistoryTile extends StatelessWidget {
  final ChampionshipRound round;
  final Championship championship;
  final VoidCallback onTap;
  const RoundHistoryTile({super.key, required this.round, required this.championship, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final winner = round.winner;
    final winnerName = winner == null ? null : championship.playerById(winner.playerId)?.name;
    return Pressable(
      onTap: onTap,
      pressedScale: 0.98,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white.withOpacity(0.05),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
        ),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              color: ChampionshipStyle.accent(championship.colorIndex).withOpacity(0.22),
              border: Border.all(color: ChampionshipStyle.accent(championship.colorIndex).withOpacity(0.5)),
            ),
            child: Center(
              child: Text('M${round.roundNumber}',
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 13, fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Manche ${round.roundNumber} · ${round.isMix ? '🔀 ' : ''}${round.themeLabel ?? 'Partie Touchly'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                '${formatChampionshipDateTime(round.playedAt)}${winnerName == null ? '' : ' · 👑 $winnerName'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(_pts(round.weightedTeamScore),
                style: const TextStyle(color: TouchlyColors.white, fontSize: 14, fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            MultiplierChip(tenths: round.multiplierTenths),
          ]),
        ]),
      ),
    );
  }
}

/// Récapitulatif détaillé d'une manche.
Future<void> showRoundDetailSheet(BuildContext context, Championship championship, ChampionshipRound round) {
  final rows = [
    for (final s in round.scores)
      if (championship.playerById(s.playerId) != null) (championship.playerById(s.playerId)!, s),
  ]..sort((a, b) {
      final byPoints = b.$2.weightedScore.compareTo(a.$2.weightedScore);
      return byPoints != 0 ? byPoints : a.$1.position.compareTo(b.$1.position);
    });

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: TouchlyColors.sheet,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: Text('Manche ${round.roundNumber}',
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 24, fontWeight: FontWeight.w900)),
            ),
            MultiplierChip(tenths: round.multiplierTenths, large: true),
          ]),
          const SizedBox(height: 4),
          Text(
            '${round.isMix ? '🔀 ' : ''}${round.themeLabel ?? 'Partie Touchly'} · ${formatChampionshipDateTime(round.playedAt)}'
            '${round.questionsPlayed == null ? '' : ' · ${round.questionsPlayed} questions'}',
            style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          GlassCard(
            tint: TouchlyColors.yellow,
            borderColor: TouchlyColors.yellow.withOpacity(0.3),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Text('🏆', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Score de l\'équipe',
                      style: TextStyle(color: TouchlyColors.textSub, fontSize: 12, fontWeight: FontWeight.w700)),
                  Text(
                    '${ChampionshipRules.formatPoints(round.rawTeamScore)} × ${round.multiplierLabel.substring(1)} = ${_pts(round.weightedTeamScore)}',
                    style: const TextStyle(color: TouchlyColors.white, fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          for (final (player, score) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white.withOpacity(score.present ? 0.06 : 0.025),
                  border: Border.all(
                      color: score.isWinner ? TouchlyColors.yellow.withOpacity(0.5) : Colors.white.withOpacity(0.08)),
                ),
                child: Row(children: [
                  ChampionshipAvatar(name: player.name, position: player.position, size: 34, dimmed: !score.present),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${player.name}${score.isWinner ? '  👑' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: score.present ? TouchlyColors.white : TouchlyColors.textSub,
                              fontSize: 14,
                              fontWeight: FontWeight.w800)),
                      Text(
                        !score.present
                            ? 'Absent ce soir-là'
                            : '✅ ${score.correctAnswers} bonne${score.correctAnswers > 1 ? 's' : ''} réponse${score.correctAnswers > 1 ? 's' : ''}'
                                ' · 💣 ${score.bombs}${score.eliminated ? ' (éliminé)' : ''}',
                        style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(score.present ? '+${ChampionshipRules.formatPoints(score.weightedScore)}' : '—',
                        style: TextStyle(
                            color: score.isWinner ? TouchlyColors.yellow : TouchlyColors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900)),
                    if (score.present)
                      Text('brut ${ChampionshipRules.formatPoints(score.rawScore)}',
                          style: const TextStyle(color: TouchlyColors.textSub, fontSize: 10.5, fontWeight: FontWeight.w600)),
                  ]),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          const ScoringRulesNote(),
        ],
      ),
    ),
  );
}

/// Rappel du barème (affiché dans les détails).
class ScoringRulesNote extends StatelessWidget {
  const ScoringRulesNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'Barème : +${ChampionshipRules.pointsPerCorrectAnswer} par bonne réponse · '
      '−${ChampionshipRules.pointsPerBomb} par bombe (jamais sous 0) · '
      '+${ChampionshipRules.winnerBonus} pour le vainqueur, puis × le multiplicateur de la manche.',
      textAlign: TextAlign.center,
      style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.85), fontSize: 11, height: 1.45),
    );
  }
}

// ─────────────────────────────────────────────
//  Cartes (liste, accueil)
// ─────────────────────────────────────────────

/// Aperçu en direct de l'identité (création / modification).
class ChampionshipIdentityPreview extends StatelessWidget {
  final String name;
  final String emoji;
  final int colorIndex;
  final String subtitle;
  const ChampionshipIdentityPreview({
    super.key,
    required this.name,
    required this.emoji,
    required this.colorIndex,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final display = name.trim().isEmpty ? 'Votre championnat' : name.trim();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: ChampionshipStyle.cardGradient(colorIndex),
        border: Border.all(color: ChampionshipStyle.accent(colorIndex).withOpacity(0.6)),
        boxShadow: [BoxShadow(color: ChampionshipStyle.accent(colorIndex).withOpacity(0.25), blurRadius: 24)],
      ),
      child: Row(children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: ChampionshipCrest(key: ValueKey('$emoji$colorIndex'), emoji: emoji, colorIndex: colorIndex, size: 60),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('TOUCHLY CHAMPIONSHIP',
                style: TextStyle(
                    color: TouchlyColors.yellow, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
            const SizedBox(height: 3),
            Text('${display.toUpperCase()} $emoji',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: name.trim().isEmpty ? TouchlyColors.textSub : TouchlyColors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    height: 1.15)),
            const SizedBox(height: 4),
            Text(subtitle,
                style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }
}

/// Carte d'un championnat dans la liste.
class ChampionshipListCard extends StatelessWidget {
  final Championship championship;
  final VoidCallback onTap;
  const ChampionshipListCard({super.key, required this.championship, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = championship;
    final leader = c.leader;
    return Pressable(
      onTap: onTap,
      pressedScale: 0.98,
      child: Opacity(
        opacity: c.isFinished ? 0.85 : 1,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: c.isFinished ? null : ChampionshipStyle.cardGradient(c.colorIndex),
            color: c.isFinished ? Colors.white.withOpacity(0.05) : null,
            border: Border.all(
                color: c.isFinished
                    ? Colors.white.withOpacity(0.10)
                    : ChampionshipStyle.accent(c.colorIndex).withOpacity(0.5)),
          ),
          child: Row(children: [
            ChampionshipCrest(emoji: c.emoji, colorIndex: c.colorIndex, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: TouchlyColors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(width: 6),
                  ChampionshipStatusChip(finished: c.isFinished),
                ]),
                const SizedBox(height: 3),
                Text(
                  '${c.roundsPlayed} partie${c.roundsPlayed > 1 ? 's' : ''} · ${c.players.length} joueurs'
                  '${leader == null ? '' : ' · ${c.isFinished ? '🏆' : '👑'} ${leader.player.name}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(ChampionshipRules.formatPoints(c.totalPoints),
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
              const Text('pts', style: TextStyle(color: TouchlyColors.textSub, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Accueil : mise en avant du championnat en cours.
class ChampionshipResumeCard extends StatelessWidget {
  final Championship championship;
  final int otherCount;
  final VoidCallback onResume;
  final VoidCallback onOpen;
  final VoidCallback onSeeAll;

  const ChampionshipResumeCard({
    super.key,
    required this.championship,
    required this.otherCount,
    required this.onResume,
    required this.onOpen,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    final c = championship;
    return Pressable(
      onTap: onOpen,
      pressedScale: 0.985,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: ChampionshipStyle.cardGradient(c.colorIndex),
          border: Border.all(color: ChampionshipStyle.accent(c.colorIndex).withOpacity(0.55)),
        ),
        child: Column(children: [
          Row(children: [
            ChampionshipCrest(emoji: c.emoji, colorIndex: c.colorIndex, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${c.name.toUpperCase()} ${c.emoji}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 2),
                Text(
                  '${c.roundsPlayed} partie${c.roundsPlayed > 1 ? 's' : ''} jouée${c.roundsPlayed > 1 ? 's' : ''} · Championnat en cours',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ]),
            ),
            MultiplierChip(tenths: c.nextMultiplierTenths, highlight: true),
          ]),
          const SizedBox(height: 12),
          YellowButton(label: 'Reprendre le championnat', icon: Icons.emoji_events_rounded, onTap: onResume, height: 48),
          const SizedBox(height: 2),
          TextButton(
            onPressed: onSeeAll,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text(
              otherCount > 0 ? 'Tous mes championnats (${otherCount + 1})' : 'Tous mes championnats',
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Accueil, section Explorer : invitation ou accès aux championnats.
class ChampionshipExploreCard extends StatelessWidget {
  final int count;
  final VoidCallback onCreate;
  final VoidCallback onOpenList;
  const ChampionshipExploreCard({super.key, required this.count, required this.onCreate, required this.onOpenList});

  @override
  Widget build(BuildContext context) {
    final hasAny = count > 0;
    return Pressable(
      onTap: hasAny ? onOpenList : onCreate,
      pressedScale: 0.985,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [TouchlyColors.yellow.withOpacity(0.20), TouchlyColors.bgDark.withOpacity(0.4)],
          ),
          border: Border.all(color: TouchlyColors.yellow.withOpacity(0.35)),
        ),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: TouchlyColors.primaryButtonGradient,
              boxShadow: [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.35), blurRadius: 16)],
            ),
            child: const Icon(Icons.emoji_events_rounded, color: TouchlyColors.navy, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('TOUCHLY CHAMPIONSHIP',
                  style: TextStyle(color: TouchlyColors.yellow, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.3)),
              const SizedBox(height: 3),
              Text(
                hasAny
                    ? 'Mes championnats · $count enregistré${count > 1 ? 's' : ''}'
                    : 'Transformez vos soirées Touchly en véritable compétition !',
                style: const TextStyle(color: TouchlyColors.white, fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.3),
              ),
              const SizedBox(height: 8),
              Text(hasAny ? 'Voir le classement ›' : 'Créer un championnat ›',
                  style: const TextStyle(color: TouchlyColors.yellow, fontSize: 12.5, fontWeight: FontWeight.w900)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Message plein écran (erreur, vide).
class ChampionshipMessage extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const ChampionshipMessage({
    super.key,
    required this.emoji,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(emoji, style: const TextStyle(fontSize: 54)),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: TouchlyColors.white, fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 14, height: 1.4)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 22),
            YellowButton(label: actionLabel!, icon: Icons.arrow_forward_rounded, onTap: onAction),
          ],
        ]),
      ),
    );
  }
}

/// En-tête simple des écrans championnat.
class ChampionshipTopBar extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  final VoidCallback? onBack;
  const ChampionshipTopBar({super.key, required this.title, this.actions = const [], this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
      child: Row(children: [
        TouchlyBackButton(onTap: onBack),
        const SizedBox(width: 12),
        const Icon(Icons.emoji_events_rounded, color: TouchlyColors.yellow, size: 20),
        const SizedBox(width: 6),
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900)),
        ),
        ...actions,
      ]),
    );
  }
}
