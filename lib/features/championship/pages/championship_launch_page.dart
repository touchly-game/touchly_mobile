import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/championship_rules.dart';
import 'package:touchly/features/championship/data/championship_launcher.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/widgets/championship_widgets.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';

/// Reprise d'un championnat : on confirme qui est là ce soir, on choisit
/// le jeu (un thème ou Touchly Mix), puis on lance la manche suivante.
class ChampionshipLaunchPage extends StatefulWidget {
  final String championshipId;
  final AppTheme? initialTheme;
  final bool initialMix;
  final bool initialAperoMode;
  final List<String>? initialPresentIds;

  const ChampionshipLaunchPage({
    super.key,
    required this.championshipId,
    this.initialTheme,
    this.initialMix = false,
    this.initialAperoMode = false,
    this.initialPresentIds,
  });

  @override
  State<ChampionshipLaunchPage> createState() => _ChampionshipLaunchPageState();
}

const _mixChoice = '__touchly_mix__';

class _ChampionshipLaunchPageState extends State<ChampionshipLaunchPage> {
  final _repo = ChampionshipRepository.instance;
  final _economy = EconomyRepository.instance;

  Championship? _c;
  List<AppTheme> _themes = [];
  Map<String, ThemeProgress> _progress = {};
  final Set<String> _present = {};
  late bool _apero = widget.initialAperoMode;
  String? _choice;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_loading) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _repo.fetchChampionship(widget.championshipId),
        _economy.fetchThemeProgress(),
      ]);
      final c = results[0] as Championship?;
      final progress = results[1] as Map<String, ThemeProgress>;
      final themes = await _economy.fetchThemesByIds(progress.keys.toList())
        ..sort((a, b) => a.name.compareTo(b.name));
      if (!mounted) return;

      final ids = {for (final p in c?.players ?? const <ChampionshipPlayer>[]) p.id};
      final wanted = widget.initialPresentIds?.where(ids.contains).toSet();
      final playable = {for (final t in themes) if ((progress[t.id]?.availableQuestions ?? 0) > 0) t.id};

      setState(() {
        _c = c;
        _progress = progress;
        _themes = themes;
        _present
          ..clear()
          ..addAll(wanted != null && wanted.length >= ChampionshipRules.minPlayers ? wanted : ids);
        _choice ??= widget.initialMix && playable.isNotEmpty
            ? _mixChoice
            : (widget.initialTheme != null && playable.contains(widget.initialTheme!.id) ? widget.initialTheme!.id : null);
        _error = false;
      });
    } catch (e) {
      debugPrint('Championnat — préparation de la manche : $e');
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _available(AppTheme t) => _progress[t.id]?.availableQuestions ?? 0;

  bool get _canLaunch => _c != null && _c!.isActive && _present.length >= ChampionshipRules.minPlayers && _choice != null;

  void _togglePresent(ChampionshipPlayer p) {
    final isPresent = _present.contains(p.id);
    if (isPresent && _present.length <= ChampionshipRules.minPlayers) {
      showTouchlySnack(context, 'Il faut au moins 2 joueurs présents pour lancer une manche.', error: true);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => isPresent ? _present.remove(p.id) : _present.add(p.id));
  }

  void _launch() {
    final c = _c;
    if (c == null || !_canLaunch) return;
    HapticFeedback.heavyImpact();
    final present = [for (final p in c.players) if (_present.contains(p.id)) p];

    if (_choice == _mixChoice) {
      final draft = ChampionshipLauncher.draftFor(c, present: present, isMix: true);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ChampionshipLauncher.mixPage(draft: draft, aperoMode: _apero)),
      );
      return;
    }

    final theme = _themes.firstWhere((t) => t.id == _choice);
    final draft = ChampionshipLauncher.draftFor(c, present: present, isMix: false, theme: theme);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => ChampionshipLauncher.gamePage(draft: draft, theme: theme, aperoMode: _apero)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: TouchlyColors.bgDeep,
      body: TouchlyBackground(
        child: SafeArea(
          child: Column(children: [
            ChampionshipTopBar(title: c?.name ?? 'Championnat'),
            Expanded(child: _body(c)),
            if (c != null && c.isActive)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                child: YellowButton(
                  label: 'Lancer la manche ${c.nextRoundNumber}',
                  icon: Icons.play_arrow_rounded,
                  height: 60,
                  onTap: _canLaunch ? _launch : null,
                ),
              ),
          ]),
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
        subtitle: _error ? 'Vérifie ta connexion puis réessaie.' : 'Il a peut-être été supprimé.',
        actionLabel: _error ? 'Réessayer' : null,
        onAction: _error ? _load : null,
      );
    }
    if (c.isFinished) {
      return const ChampionshipMessage(
        emoji: '🏁',
        title: 'Championnat terminé',
        subtitle: 'Son classement est figé. Crée un nouveau championnat pour repartir à x1.0 !',
      );
    }

    final standings = {for (final s in c.standings) s.player.id: s};
    final next = c.nextMultiplierTenths;
    final hasThemes = _themes.any((t) => _available(t) > 0);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      children: [
        // ── La prochaine manche et son multiplicateur
        FadeSlideIn(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: ChampionshipStyle.cardGradient(c.colorIndex),
              border: Border.all(color: ChampionshipStyle.accent(c.colorIndex).withOpacity(0.6)),
            ),
            child: Row(children: [
              ChampionshipCrest(emoji: c.emoji, colorIndex: c.colorIndex, size: 58),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('PROCHAINE MANCHE',
                      style: TextStyle(color: TouchlyColors.yellow, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1.3)),
                  Text('Manche ${c.nextRoundNumber}',
                      style: const TextStyle(color: TouchlyColors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                  Text(
                    c.roundsPlayed == 0
                        ? 'Le multiplicateur grimpe de 0.1 à chaque manche validée.'
                        : 'Les points de ce soir compteront ${ChampionshipRules.formatMultiplier(next)} !',
                    style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w600),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              MultiplierChip(tenths: next, highlight: true, large: true),
            ]),
          ),
        ),
        const SizedBox(height: 24),

        // ── Qui est là ce soir ?
        Row(children: [
          const Expanded(
            child: Text('Qui est là ce soir ?',
                style: TextStyle(color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          ),
          Text('${_present.length}/${c.players.length} présents',
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 4),
        const Text('Même équipe que d\'habitude ? Touchez un joueur absent : il garde ses points, sans en gagner ce soir.',
            style: TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, height: 1.35)),
        const SizedBox(height: 12),
        for (final p in c.players)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _PresenceTile(
              player: p,
              present: _present.contains(p.id),
              standing: c.roundsPlayed > 0 ? standings[p.id] : null,
              onTap: () => _togglePresent(p),
            ),
          ),
        const SizedBox(height: 6),
        _AperoSwitch(
          value: _apero,
          onChanged: (v) {
            HapticFeedback.selectionClick();
            setState(() => _apero = v);
          },
        ),
        const SizedBox(height: 24),

        // ── À quoi jouez-vous ?
        const Text('À quoi jouez-vous ?',
            style: TextStyle(color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        if (!hasThemes)
          const GlassCard(
            child: Text('Aucun thème avec des questions disponibles pour le moment. Débloque un thème dans la boutique.',
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 13, height: 1.4)),
          )
        else ...[
          _GameOption(
            selected: _choice == _mixChoice,
            leading: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(colors: [TouchlyColors.violet, TouchlyColors.violet.withOpacity(0.5)]),
              ),
              child: const Center(child: Text('🔀', style: TextStyle(fontSize: 22))),
            ),
            title: 'Touchly Mix',
            subtitle: 'Chacun son thème, une seule manche !',
            onTap: () => setState(() => _choice = _mixChoice),
          ),
          for (final t in _themes)
            _GameOption(
              selected: _choice == t.id,
              enabled: _available(t) > 0,
              leading: ThemeThumb(theme: t, size: 46, radius: 14, dimmed: _available(t) == 0),
              title: t.name,
              subtitle: _available(t) > 0 ? '${_available(t)} questions disponibles' : 'Aucune question disponible',
              onTap: () {
                if (_available(t) == 0) {
                  showTouchlySnack(context, 'Ce thème n\'a plus de question disponible.', error: true);
                  return;
                }
                setState(() => _choice = t.id);
              },
            ),
        ],
      ],
    );
  }
}

class _PresenceTile extends StatelessWidget {
  final ChampionshipPlayer player;
  final bool present;
  final PlayerStanding? standing;
  final VoidCallback onTap;
  const _PresenceTile({required this.player, required this.present, required this.standing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.98,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white.withOpacity(present ? 0.07 : 0.025),
          border: Border.all(color: present ? TouchlyColors.success.withOpacity(0.45) : Colors.white.withOpacity(0.08)),
        ),
        child: Row(children: [
          ChampionshipAvatar(name: player.name, position: player.position, size: 36, dimmed: !present),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(player.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: present ? TouchlyColors.white : TouchlyColors.textSub,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      decoration: present ? null : TextDecoration.lineThrough)),
              Text(
                present
                    ? (standing == null
                        ? 'Présent'
                        : '${standing!.rank == 1 ? '👑 ' : ''}${standing!.rank}${standing!.rank == 1 ? 'er' : 'e'} · '
                            '${ChampionshipRules.formatPoints(standing!.points)} pts')
                    : 'Absent ce soir',
                style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(
              present ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              key: ValueKey(present),
              color: present ? TouchlyColors.success : TouchlyColors.textSub.withOpacity(0.5),
              size: 26,
            ),
          ),
        ]),
      ),
    );
  }
}

class _GameOption extends StatelessWidget {
  final bool selected;
  final bool enabled;
  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _GameOption({
    required this.selected,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        pressedScale: 0.98,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: selected ? TouchlyColors.yellow.withOpacity(0.12) : Colors.white.withOpacity(0.05),
              border: Border.all(
                color: selected ? TouchlyColors.yellow : Colors.white.withOpacity(0.08),
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              AnimatedScale(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                scale: selected ? 1 : 0,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: TouchlyColors.yellow),
                  child: const Icon(Icons.check_rounded, size: 16, color: TouchlyColors.navy),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _AperoSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _AperoSwitch({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        decoration: BoxDecoration(
          color: value ? TouchlyColors.amber.withOpacity(0.16) : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: value ? TouchlyColors.amber.withOpacity(0.6) : Colors.white.withOpacity(0.10)),
        ),
        child: Row(children: [
          const Text('🍻', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Mode Apéro ce soir',
                style: TextStyle(color: TouchlyColors.white, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
          Switch(value: value, onChanged: onChanged, activeColor: TouchlyColors.amber),
        ]),
      ),
    );
  }
}
