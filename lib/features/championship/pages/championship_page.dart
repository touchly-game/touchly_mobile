import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/championship_rules.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/data/team_photo_picker.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/pages/championship_create_page.dart';
import 'package:touchly/features/championship/pages/championship_launch_page.dart';
import 'package:touchly/features/championship/widgets/championship_team_sheets.dart';
import 'package:touchly/features/championship/widgets/championship_widgets.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/store/pages/theme_store_page.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

/// Écran principal d'un championnat : identité, classement, progression,
/// dernière manche, historique et "CONTINUER LE CHAMPIONNAT".
class ChampionshipPage extends StatefulWidget {
  final String championshipId;
  final Championship? initial;
  final bool justCreated;

  const ChampionshipPage({super.key, required this.championshipId, this.initial, this.justCreated = false});

  @override
  State<ChampionshipPage> createState() => _ChampionshipPageState();
}

enum _MenuAction { addPlayer, photo, edit, finish, delete }

class _ChampionshipPageState extends State<ChampionshipPage> {
  final _repo = ChampionshipRepository.instance;

  Championship? _c;
  bool _loading = true;
  bool _error = false;
  int _pending = 0;

  // Photo d'équipe en cours d'envoi (aperçu local immédiat).
  Uint8List? _uploadingPhoto;
  bool _photoBusy = false;

  @override
  void initState() {
    super.initState();
    _c = widget.initial;
    _loading = _c == null;
    _load().then((_) => _recoverLostPhoto());
  }

  Future<void> _load() async {
    if (_c == null && !_loading) setState(() => _loading = true);
    try {
      final c = await _repo.fetchChampionship(widget.championshipId);
      final pending = await _repo.pendingCount();
      if (!mounted) return;
      setState(() {
        _c = c;
        _pending = pending;
        _error = false;
      });
    } catch (e) {
      debugPrint('Championnat — chargement : $e');
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _continue() async {
    final c = _c;
    if (c == null || c.isFinished) return;
    HapticFeedback.mediumImpact();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ChampionshipLaunchPage(championshipId: c.id)));
    if (mounted) _load();
  }

  Future<void> _onMenu(_MenuAction action) async {
    final c = _c;
    if (c == null) return;
    switch (action) {
      case _MenuAction.addPlayer:
        await _addPlayer(c);
      case _MenuAction.photo:
        await _editPhoto(c);
      case _MenuAction.edit:
        final changed = await Navigator.push<bool>(
            context, MaterialPageRoute(builder: (_) => ChampionshipCreatePage(editing: c)));
        if (changed == true && mounted) _load();
      case _MenuAction.finish:
        await _confirmFinish(c);
      case _MenuAction.delete:
        await _confirmDelete(c);
    }
  }

  Future<void> _confirmFinish(Championship c) async {
    final leader = c.leader;
    final ok = await _confirm(
      title: 'Terminer « ${c.name} » ?',
      body: '${leader == null ? '' : '${leader.player.name} remporte le championnat avec '
          '${ChampionshipRules.formatPoints(leader.points)} pts. '}'
          'Le classement sera figé : plus aucune manche ne pourra être ajoutée. '
          'Le championnat restera consultable.',
      confirmLabel: 'Terminer',
      destructive: false,
    );
    if (!ok) return;
    try {
      await _repo.finish(c.id);
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      showTouchlySnack(context, '🏁 Championnat terminé. Bravo à toute l\'équipe !');
      _load();
    } on ChampionshipException catch (e) {
      if (mounted) showTouchlySnack(context, e.message, error: true);
    }
  }

  Future<void> _confirmDelete(Championship c) async {
    final ok = await _confirm(
      title: 'Supprimer « ${c.name} » ?',
      body: 'Le championnat, ses ${c.roundsPlayed} manche${c.roundsPlayed > 1 ? 's' : ''} et tout le classement '
          'seront supprimés définitivement. Cette action est irréversible.',
      confirmLabel: 'Supprimer définitivement',
      destructive: true,
    );
    if (!ok) return;
    try {
      await _repo.delete(c.id, photoPath: c.photoPath);
      if (!mounted) return;
      showTouchlySnack(context, 'Championnat supprimé.');
      Navigator.pop(context, true);
    } on ChampionshipException catch (e) {
      if (mounted) showTouchlySnack(context, e.message, error: true);
    }
  }

  // ── Ajouter un joueur ──────────────────────────────────────

  Future<void> _addPlayer(Championship c) async {
    if (!c.isActive) return;
    final added = await showAddPlayerSheet(context, c, onBuyPoints: _openStore);
    if (added == null || !mounted) return;
    showTouchlySnack(context, '🎉 $added rejoint le championnat ! Il démarre à 0 point.');
    _load();
  }

  Future<void> _openStore() =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const ThemeStorePage()));

  // ── Photo d'équipe ─────────────────────────────────────────

  Future<void> _editPhoto(Championship c) async {
    if (_photoBusy) return;
    final action = await showTeamPhotoMenu(context, c);
    if (action == null || !mounted) return;
    if (action == TeamPhotoAction.remove) {
      final ok = await _confirm(
        title: 'Supprimer la photo d\'équipe ?',
        body: 'Le blason ${c.emoji} reprendra sa place. La photo sera supprimée définitivement.',
        confirmLabel: 'Supprimer',
        destructive: true,
      );
      if (!ok || !mounted) return;
      setState(() => _photoBusy = true);
      try {
        await _repo.removePhoto(c);
        if (mounted) showTouchlySnack(context, 'Photo supprimée.');
        await _load();
      } on ChampionshipException catch (e) {
        if (mounted) showTouchlySnack(context, e.message, error: true);
      } finally {
        if (mounted) setState(() => _photoBusy = false);
      }
      return;
    }
    final picked = await TeamPhotoPicker.pick(context, teamPhotoSourceOf(action)!);
    if (picked == null || !mounted) return;
    await _savePhoto(c, picked);
  }

  Future<void> _savePhoto(Championship c, PickedTeamPhoto picked) async {
    setState(() {
      _photoBusy = true;
      _uploadingPhoto = picked.bytes;
    });
    try {
      await _repo.uploadPhoto(c, picked.bytes, contentType: picked.contentType);
      await _load();
      if (mounted) {
        HapticFeedback.mediumImpact();
        showTouchlySnack(context, '📸 Photo d\'équipe enregistrée !');
      }
    } on ChampionshipException catch (e) {
      if (mounted) showTouchlySnack(context, e.message, error: true);
    } finally {
      if (mounted) {
        setState(() {
          _photoBusy = false;
          _uploadingPhoto = null;
        });
      }
    }
  }

  /// Android : si le système a fermé l'appli pendant la prise de vue,
  /// on propose de reprendre la photo au retour.
  Future<void> _recoverLostPhoto() async {
    final c = _c;
    if (c == null || !c.isActive || !mounted) return;
    final picked = await TeamPhotoPicker.recoverLost(context);
    if (picked == null || !mounted) return;
    final ok = await _confirm(
      title: 'Utiliser cette photo ?',
      body: 'Une photo prise juste avant la fermeture de l\'appli a été retrouvée. '
          'L\'utiliser comme photo d\'équipe de « ${c.name} » ?',
      confirmLabel: 'Utiliser',
      destructive: false,
    );
    if (ok && mounted) await _savePhoto(c, picked);
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    required bool destructive,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontWeight: FontWeight.w900, fontSize: 18, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
        content: Text(body, style: const TextStyle(color: TouchlyColors.textSub, height: 1.45)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: TouchlyColors.textSub, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel,
                style: TextStyle(
                    color: destructive ? TouchlyColors.danger : TouchlyColors.yellow, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: TouchlyColors.bgDeep,
      body: TouchlyBackground(
        child: SafeArea(
          child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.content,
                child: Column(children: [
            ChampionshipTopBar(
              title: 'Championnat',
              actions: [
                if (c != null)
                  PopupMenuButton<_MenuAction>(
                    icon: const Icon(Icons.more_vert_rounded, color: TouchlyColors.white),
                    color: TouchlyColors.surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    onSelected: _onMenu,
                    itemBuilder: (_) => [
                      if (c.isActive) ...[
                        PopupMenuItem(
                          value: _MenuAction.addPlayer,
                          enabled: c.players.length < ChampionshipRules.maxPlayers,
                          child: const _MenuRow(Icons.person_add_alt_1_rounded, 'Ajouter un joueur'),
                        ),
                        PopupMenuItem(
                          value: _MenuAction.photo,
                          child: _MenuRow(Icons.photo_camera_rounded, c.hasPhoto ? 'Photo d\'équipe' : 'Ajouter une photo d\'équipe'),
                        ),
                        const PopupMenuItem(value: _MenuAction.edit, child: _MenuRow(Icons.edit_rounded, 'Modifier le nom et l\'équipe')),
                        const PopupMenuItem(value: _MenuAction.finish, child: _MenuRow(Icons.flag_rounded, 'Terminer le championnat')),
                      ],
                      const PopupMenuItem(
                          value: _MenuAction.delete,
                          child: _MenuRow(Icons.delete_outline_rounded, 'Supprimer', color: TouchlyColors.danger)),
                    ],
                  ),
              ],
            ),
            Expanded(child: _body(c)),
            if (c != null && c.isActive)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                child: _ContinueButton(championship: c, onTap: _continue),
              ),
          ]),
              ),
        ),
      ),
    );
  }

  Widget _body(Championship? c) {
    if (_loading && c == null) {
      return const Center(child: CircularProgressIndicator(color: TouchlyColors.yellow, strokeWidth: 2.5));
    }
    if (c == null) {
      return ChampionshipMessage(
        emoji: _error ? '📡' : '🤷',
        title: _error ? 'Connexion impossible' : 'Championnat introuvable',
        subtitle: _error ? 'Vos résultats sont bien sauvegardés. Réessaie dans un instant.' : 'Il a peut-être été supprimé.',
        actionLabel: _error ? 'Réessayer' : null,
        onAction: _error ? _load : null,
      );
    }

    final accent = ChampionshipStyle.accent(c.colorIndex);
    final standings = c.standings;
    final last = c.lastRound;

    return RefreshIndicator(
      color: TouchlyColors.yellow,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        children: [
          if (_pending > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PendingBanner(count: _pending, onRetry: _load),
            ),
          FadeSlideIn(
            child: _Hero(
              championship: c,
              justCreated: widget.justCreated,
              uploadingPhoto: _uploadingPhoto,
              photoBusy: _photoBusy,
              onPhoto: c.isActive ? () => _editPhoto(c) : null,
            ),
          ),
          const SizedBox(height: 14),
          if (c.isFinished && c.leader != null) ...[
            _ChampionBanner(standing: c.leader!),
            const SizedBox(height: 14),
          ],
          MilestoneStrip(roundsPlayed: c.roundsPlayed, accent: accent),
          const SizedBox(height: 26),
          SectionHeader(title: 'Classement général', count: c.players.length),
          const SizedBox(height: 14),
          if (c.isActive && c.players.length < ChampionshipRules.maxPlayers)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _AddPlayerButton(onTap: () => _addPlayer(c)),
            ),
          if (c.roundsPlayed == 0)
            GlassCard(
              child: Column(children: [
                Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                  for (final p in c.players)
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      ChampionshipAvatar(name: p.name, position: p.position, size: 42),
                      const SizedBox(height: 4),
                      Text(p.name,
                          style: const TextStyle(color: TouchlyColors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                    ]),
                ]),
                const SizedBox(height: 12),
                const Text('Le classement apparaîtra à la fin de la première manche.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: TouchlyColors.textSub, fontSize: 13)),
              ]),
            )
          else ...[
            ChampionshipPodium(standings: standings, accent: accent),
            const SizedBox(height: 14),
            for (final s in standings)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: StandingTile(standing: s, highlight: s.rank == 1),
              ),
          ],
          if (last != null) ...[
            const SizedBox(height: 22),
            const SectionHeader(title: 'Dernière manche'),
            const SizedBox(height: 12),
            _LastRoundCard(round: last, championship: c, onTap: () => showRoundDetailSheet(context, c, last)),
            const SizedBox(height: 14),
            ScoreHistoryChart(
              rounds: c.rounds,
              accent: accent,
              onTap: (r) => showRoundDetailSheet(context, c, r),
            ),
            const SizedBox(height: 22),
            SectionHeader(title: 'Historique des manches', count: c.rounds.length),
            const SizedBox(height: 12),
            for (final r in c.rounds.reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RoundHistoryTile(round: r, championship: c, onTap: () => showRoundDetailSheet(context, c, r)),
              ),
          ],
          const SizedBox(height: 14),
          const ScoringRulesNote(),
        ],
      ),
    );
  }
}

class _AddPlayerButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddPlayerButton({required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: TouchlyColors.ink.withOpacity(0.25),
            border: Border.all(color: TouchlyColors.yellow.withOpacity(0.9), width: 2.5),
          ),
          child: Row(children: [
            const Icon(Icons.person_add_alt_1_rounded, color: TouchlyColors.yellow, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Ajouter un joueur',
                  style: TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
            ),
            const Icon(Icons.bolt_rounded, color: TouchlyColors.yellow, size: 16),
            Text('${EconomyRules.championshipPlayerCost}',
                style: const TextStyle(color: TouchlyColors.yellow, fontSize: 14, fontWeight: FontWeight.w900)),
          ]),
        ),
      );
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _MenuRow(this.icon, this.label, {this.color = TouchlyColors.white});

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
      ]);
}

class _Hero extends StatelessWidget {
  final Championship championship;
  final bool justCreated;
  final Uint8List? uploadingPhoto;
  final bool photoBusy;
  final VoidCallback? onPhoto;
  const _Hero({
    required this.championship,
    required this.justCreated,
    this.uploadingPhoto,
    this.photoBusy = false,
    this.onPhoto,
  });

  @override
  Widget build(BuildContext context) {
    final c = championship;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: ChampionshipStyle.cardGradient(c.colorIndex),
        border: Border.all(color: Colors.white.withOpacity(0.85), width: 3),
        boxShadow: [
          BoxShadow(
            color: Color.lerp(ChampionshipStyle.accent(c.colorIndex), TouchlyColors.ink, 0.5)!,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(children: [
        Row(children: [
          Pressable(
            onTap: onPhoto,
            child: Stack(clipBehavior: Clip.none, children: [
              TeamPhoto(championship: c, size: 70, previewBytes: uploadingPhoto),
              if (photoBusy)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.45),
                      borderRadius: BorderRadius.circular(70 * 0.32),
                    ),
                    child: const Center(
                      child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(color: TouchlyColors.yellow, strokeWidth: 2.4)),
                    ),
                  ),
                )
              else if (onPhoto != null)
                Positioned(
                  right: -6,
                  bottom: -6,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: TouchlyColors.yellow,
                      shape: BoxShape.circle,
                      border: Border.all(color: TouchlyColors.ink, width: 2),
                    ),
                    child: Icon(c.hasPhoto ? Icons.edit_rounded : Icons.photo_camera_rounded,
                        size: 13, color: TouchlyColors.ink),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Flexible(
                  child: Text('TOUCHLY CHAMPIONSHIP',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: TouchlyColors.yellow, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.3)),
                ),
                const SizedBox(width: 6),
                ChampionshipStatusChip(finished: c.isFinished),
              ]),
              const SizedBox(height: 4),
              Text('${c.name.toUpperCase()} ${c.emoji}',
                  style: const TextStyle(fontFamily: TouchlyFonts.card, 
                      color: TouchlyColors.white, fontSize: 19, fontWeight: FontWeight.w900, height: 1.15, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
              const SizedBox(height: 4),
              Text(
                justCreated ? '✨ Créé à l\'instant' : 'Créé le ${formatChampionshipDate(c.createdAt)}',
                style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          _Stat(value: '${c.roundsPlayed}', label: c.roundsPlayed > 1 ? 'manches jouées' : 'manche jouée'),
          _Stat(value: ChampionshipRules.formatPoints(c.totalPoints), label: 'points au total'),
          Expanded(
            child: Column(children: [
              c.isFinished
                  ? Text(ChampionshipRules.formatMultiplier(c.currentMultiplierTenths),
                      style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 20, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))]))
                  : MultiplierChip(tenths: c.nextMultiplierTenths, highlight: true, large: true),
              const SizedBox(height: 4),
              Text(c.isFinished ? 'dernier multiplicateur' : 'prochaine manche',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 22, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
          ),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _ChampionBanner extends StatelessWidget {
  final PlayerStanding standing;
  const _ChampionBanner({required this.standing});

  @override
  Widget build(BuildContext context) => GlassCard(
        tint: TouchlyColors.yellow,
        borderColor: TouchlyColors.yellow.withOpacity(0.45),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const Text('🏆', style: TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('CHAMPION DU CHAMPIONNAT',
                  style: TextStyle(color: TouchlyColors.yellow, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
              Text('${standing.player.name} · ${ChampionshipRules.formatPoints(standing.points)} pts',
                  style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 17, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
            ]),
          ),
        ]),
      );
}

class _LastRoundCard extends StatelessWidget {
  final ChampionshipRound round;
  final Championship championship;
  final VoidCallback onTap;
  const _LastRoundCard({required this.round, required this.championship, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final winner = round.winner;
    final winnerName = winner == null ? null : championship.playerById(winner.playerId)?.name;
    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('Manche ${round.roundNumber} terminée',
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 16, fontWeight: FontWeight.w900)),
            ),
            Text(formatChampionshipDateTime(round.playedAt),
                style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            const Text('Coefficient appliqué',
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 13, fontWeight: FontWeight.w600)),
            const Spacer(),
            MultiplierChip(tenths: round.multiplierTenths),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Score de l\'équipe',
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 13, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('${ChampionshipRules.formatPoints(round.weightedTeamScore)} points',
                style: const TextStyle(color: TouchlyColors.yellow, fontSize: 15, fontWeight: FontWeight.w900)),
          ]),
          if (winnerName != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              const Text('Vainqueur', style: TextStyle(color: TouchlyColors.textSub, fontSize: 13, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('👑 $winnerName',
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
            ]),
          ],
          const SizedBox(height: 10),
          const Text('Voir le détail de la manche ›',
              style: TextStyle(color: TouchlyColors.yellow, fontSize: 12.5, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  final int count;
  final VoidCallback onRetry;
  const _PendingBanner({required this.count, required this.onRetry});

  @override
  Widget build(BuildContext context) => GlassCard(
        tint: TouchlyColors.warn,
        borderColor: TouchlyColors.warn.withOpacity(0.5),
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(children: [
          const Text('📶', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$count manche${count > 1 ? 's' : ''} gardée${count > 1 ? 's' : ''} sur ce téléphone, '
              'en attente de connexion pour être ajoutée${count > 1 ? 's' : ''}.',
              style: const TextStyle(color: TouchlyColors.white, fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Réessayer', style: TextStyle(color: TouchlyColors.yellow, fontWeight: FontWeight.w900)),
          ),
        ]),
      );
}

class _ContinueButton extends StatelessWidget {
  final Championship championship;
  final VoidCallback onTap;
  const _ContinueButton({required this.championship, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = championship;
    final first = c.roundsPlayed == 0;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 66,
        width: double.infinity,
        decoration: touchlySticker(color: TouchlyColors.yellow, radius: 33, depth: 5),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(first ? 'LANCER LA PREMIÈRE MANCHE' : 'CONTINUER LE CHAMPIONNAT',
              style: const TextStyle(fontFamily: TouchlyFonts.display,
                  color: TouchlyColors.ink, fontSize: 19, letterSpacing: 0.6)),
          const SizedBox(height: 2),
          Text('Manche ${c.nextRoundNumber} · ${ChampionshipRules.formatMultiplier(c.nextMultiplierTenths)}',
              style: TextStyle(color: TouchlyColors.ink.withOpacity(0.75), fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
