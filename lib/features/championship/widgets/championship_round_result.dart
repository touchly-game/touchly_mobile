import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/championship_rules.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/data/pending_round_queue.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/pages/championship_page.dart';
import 'package:touchly/features/championship/widgets/championship_widgets.dart';
import 'package:touchly/features/game/models/game_end_info.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

/// Bloc de fin de partie : valide la manche du championnat (une seule
/// fois), puis met en scène le multiplicateur et la progression.
class ChampionshipRoundResultCard extends StatefulWidget {
  final ChampionshipRoundDraft draft;
  final GameEndInfo info;
  const ChampionshipRoundResultCard({super.key, required this.draft, required this.info});

  @override
  State<ChampionshipRoundResultCard> createState() => _ChampionshipRoundResultCardState();
}

class _ChampionshipRoundResultCardState extends State<ChampionshipRoundResultCard> {
  /// Une validation par manche, même si l'écran est reconstruit.
  static final Map<String, Future<RoundRecordResult>> _inFlight = {};

  RoundRecordResult? _res;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _record();
  }

  List<PlayerGameResult> get _results {
    final s = widget.info.session;
    return [
      for (final p in s.players)
        PlayerGameResult(correctAnswers: p.points, bombs: p.bombs, isWinner: s.winner?.id == p.id),
    ];
  }

  Future<void> _record({bool retry = false}) async {
    final id = widget.draft.clientRoundId;
    if (!_busy) setState(() => _busy = true); // pas de setState pendant initState
    Future<RoundRecordResult> send() => ChampionshipRepository.instance.recordRound(
          widget.draft,
          _results,
          gameSessionId: widget.info.serverSessionId,
          questionsPlayed: widget.info.questionsPlayed,
        );
    final future = retry ? (_inFlight[id] = send()) : (_inFlight[id] ??= send());

    RoundRecordResult res;
    try {
      res = await future;
    } catch (e) {
      debugPrint('Championnat — validation : $e');
      res = const RoundRecordResult.queued();
    }
    if (res.outcome == SendOutcome.retryLater) _inFlight.remove(id);
    if (!mounted) return;
    if (res.outcome == SendOutcome.recorded) HapticFeedback.heavyImpact();
    setState(() {
      _res = res;
      _busy = false;
    });
  }

  void _openChampionship() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChampionshipPage(championshipId: widget.draft.championshipId)),
    );
  }

  String _nameOf(String playerId) {
    for (final p in widget.draft.allPlayers) {
      if (p.id == playerId) return p.name;
    }
    return '?';
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final accent = ChampionshipStyle.accent(d.colorIndex);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: ChampionshipStyle.cardGradient(d.colorIndex),
        border: Border.all(color: accent.withOpacity(0.6)),
      ),
      child: Column(children: [
        Row(children: [
          ChampionshipCrest(emoji: d.championshipEmoji, colorIndex: d.colorIndex, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('TOUCHLY CHAMPIONSHIP',
                  style: TextStyle(color: TouchlyColors.yellow, fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 1.3)),
              Text(d.championshipName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 14, fontWeight: FontWeight.w900)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: KeyedSubtree(key: ValueKey(_busy ? 'busy' : _res?.outcome.name), child: _content()),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _openChampionship,
          child: const Text('Voir le classement du championnat ›',
              style: TextStyle(color: TouchlyColors.yellow, fontSize: 13, fontWeight: FontWeight.w900)),
        ),
      ]),
    );
  }

  Widget _content() {
    if (_busy) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: TouchlyColors.yellow)),
          SizedBox(width: 10),
          Text('Validation de la manche…',
              style: TextStyle(color: TouchlyColors.textSub, fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
      );
    }

    final res = _res!;
    switch (res.outcome) {
      case SendOutcome.retryLater:
        return _Notice(
          emoji: '📶',
          text: 'Pas de connexion : la manche est gardée sur ce téléphone et sera ajoutée '
              'au championnat automatiquement dès le retour du réseau.',
          actionLabel: 'Réessayer maintenant',
          onAction: () => _record(retry: true),
        );
      case SendOutcome.rejected:
        return _Notice(emoji: '⚠️', text: ChampionshipException.messageFor(res.errorCode ?? ''));
      case SendOutcome.recorded:
        return _Validated(round: res.round!, nameOf: _nameOf);
    }
  }
}

class _Validated extends StatelessWidget {
  final ChampionshipRound round;
  final String Function(String playerId) nameOf;
  const _Validated({required this.round, required this.nameOf});

  @override
  Widget build(BuildContext context) {
    final best = [...round.scores.where((s) => s.present)]..sort((a, b) => b.weightedScore.compareTo(a.weightedScore));
    final milestone = ChampionshipRules.milestoneReachedAt(round.roundNumber);
    final nextTenths = ChampionshipRules.nextMultiplierTenths(round.roundNumber);

    return Column(children: [
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: const Duration(milliseconds: 600),
        curve: Curves.elasticOut,
        builder: (context, v, child) => Transform.scale(scale: v, child: child),
        child: Text('MANCHE ${round.roundNumber} VALIDÉE ✓',
            style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 0.6, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
      ),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
          child: Text('${ChampionshipRules.formatPoints(round.rawTeamScore)} pts',
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 15, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 8),
        MultiplierChip(tenths: round.multiplierTenths, large: true),
        const SizedBox(width: 8),
        Flexible(
          child: TweenAnimationBuilder<int>(
            tween: IntTween(begin: round.rawTeamScore, end: round.weightedTeamScore),
            duration: const Duration(milliseconds: 1300),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => Text('= ${ChampionshipRules.formatPoints(v)}',
                style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.yellow, fontSize: 22, fontWeight: FontWeight.w900)),
          ),
        ),
      ]),
      const SizedBox(height: 2),
      const Text('score de l\'équipe pour cette manche',
          style: TextStyle(color: TouchlyColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600)),
      if (best.isNotEmpty && best.first.weightedScore > 0) ...[
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          for (final s in best.take(3))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('${s.isWinner ? '👑 ' : ''}${nameOf(s.playerId)} +${ChampionshipRules.formatPoints(s.weightedScore)}',
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 12, fontWeight: FontWeight.w800)),
            ),
        ]),
      ],
      const SizedBox(height: 12),
      if (milestone != null)
        FadeSlideIn(
          delayMs: 500,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: TouchlyColors.yellow.withOpacity(0.14),
              border: Border.all(color: TouchlyColors.yellow.withOpacity(0.5)),
            ),
            child: Row(children: [
              Text(milestone.emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Nouveau palier débloqué : « ${milestone.title} » !',
                    style: const TextStyle(color: TouchlyColors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
              ),
            ]),
          ),
        ),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('Prochaine manche',
            style: TextStyle(color: TouchlyColors.textSub, fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(width: 8),
        MultiplierChip(tenths: nextTenths, highlight: true),
        const SizedBox(width: 6),
        const Text('🔥', style: TextStyle(fontSize: 15)),
      ]),
    ]);
  }
}

class _Notice extends StatelessWidget {
  final String emoji;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _Notice({required this.emoji, required this.text, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(color: TouchlyColors.white, fontSize: 13, height: 1.4)),
          ),
        ]),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 10),
          YellowButton(label: actionLabel!, icon: Icons.refresh_rounded, onTap: onAction, height: 44),
        ],
      ]);
}
