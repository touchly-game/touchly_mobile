import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/data/championship_launcher.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/data/pending_round_queue.dart';
import 'package:touchly/features/championship/pages/championship_create_page.dart';
import 'package:touchly/features/championship/pages/championship_launch_page.dart';
import 'package:touchly/features/championship/widgets/championship_mode_selector.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/game/controllers/game_session_controller.dart';
import 'package:touchly/features/game/pages/game_over_page.dart';
import 'package:touchly/features/game/pages/game_play_page.dart';
import 'package:touchly/features/game/widgets/end_of_round_sheet.dart';
import 'package:touchly/features/game/widgets/seating_plan.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

/// Saisie des joueurs, choix du mode Apéro, puis plan de table (récap des
/// places autour de la table) et lancement de la partie.
/// Si [catchUpRounds] > 0 (reprise de la démo), on saisit d'abord les
/// résultats des manches déjà jouées.
class PlayerSetupPage extends StatefulWidget {
  final AppTheme theme;
  final int catchUpRounds;
  final List<String> initialNames;
  final bool initialAperoMode;

  /// Si fourni (Touchly Mix), on ne lance pas la partie : on ouvre l'écran
  /// suivant avec les noms des joueurs et le mode Apéro choisis.
  final Widget Function(List<String> names, bool aperoMode)? nextPageBuilder;

  /// Texte du bouton principal (par défaut "Lancer la partie").
  final String? startLabel;

  const PlayerSetupPage({
    super.key,
    required this.theme,
    this.catchUpRounds = 0,
    this.initialNames = const [],
    this.initialAperoMode = false,
    this.nextPageBuilder,
    this.startLabel,
  });

  @override
  State<PlayerSetupPage> createState() => _PlayerSetupPageState();
}

class _PlayerSetupPageState extends State<PlayerSetupPage> {
  static const _minPlayers = 2;
  static const _maxPlayers = 8;

  late final List<TextEditingController> _controllers;
  late bool _aperoMode;
  bool _startingCatchUp = false;

  /// Deuxième étape : le plan de table avant de lancer.
  bool _showPlan = false;

  // ── Championnat (facultatif) ───────────────────────────────
  ChampionshipIdentity? _newChampionship;
  String _championshipRequestId = newUuidV4();
  bool _creatingChampionship = false;

  /// Proposé uniquement pour une partie classique (pas en Mix ni en
  /// reprise de démo).
  bool get _offerChampionship => widget.nextPageBuilder == null && widget.catchUpRounds <= 0;

  @override
  void initState() {
    super.initState();
    final names = widget.initialNames.take(_maxPlayers).toList();
    _controllers = [
      for (final n in names) TextEditingController(text: n),
      for (var i = names.length; i < _minPlayers; i++) TextEditingController(),
    ];
    _aperoMode = widget.initialAperoMode;
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addPlayer() {
    if (_controllers.length >= _maxPlayers) return;
    HapticFeedback.selectionClick();
    setState(() => _controllers.add(TextEditingController()));
  }

  void _removePlayer(int index) {
    if (_controllers.length <= _minPlayers) return;
    HapticFeedback.selectionClick();
    setState(() {
      _controllers[index].dispose();
      _controllers.removeAt(index);
    });
  }

  List<String> get _names => _controllers.map((c) => c.text.trim()).toList();

  /// Range les noms dans l'ordre des places choisi sur le plan de table.
  void _applySeating(List<int> order) {
    final names = _names;
    for (var seat = 0; seat < order.length && seat < _controllers.length; seat++) {
      _controllers[seat].text = names[order[seat]];
    }
  }

  void _openPlan() {
    if (!_canStart) return;
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    setState(() => _showPlan = true);
  }

  String get _startLabel =>
      widget.startLabel ??
      (widget.catchUpRounds > 0
          ? 'Rattraper les manches démo'
          : _offerChampionship && _newChampionship != null
              ? 'Lancer la manche 1'
              : 'Lancer la partie');

  IconData get _startIcon => widget.catchUpRounds > 0
      ? Icons.replay_rounded
      : (_offerChampionship && _newChampionship != null ? Icons.emoji_events_rounded : Icons.rocket_launch_rounded);

  bool get _canStart =>
      !_startingCatchUp &&
      !_creatingChampionship &&
      _controllers.length >= _minPlayers &&
      _controllers.every((c) => c.text.trim().isNotEmpty);

  Future<void> _start() async {
    if (!_canStart) return;
    HapticFeedback.mediumImpact();
    final names = _names;

    final next = widget.nextPageBuilder;
    if (next != null) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => next(names, _aperoMode)),
      );
      return;
    }

    if (_offerChampionship && _newChampionship != null) {
      await _startNewChampionship(names);
      return;
    }

    final session = GameSessionController()..setPlayers(names, aperoMode: _aperoMode);

    if (widget.catchUpRounds <= 0) {
      _launch(session);
      return;
    }

    // ── Rattrapage des manches jouées en démo ──────────────────
    setState(() => _startingCatchUp = true);

    for (var i = 1; i <= widget.catchUpRounds; i++) {
      if (!mounted) return;
      final outcome = await showEndOfRoundSheet(
        context,
        controller: session,
        roundLabel: 'Manche $i/${widget.catchUpRounds} (rattrapage démo)',
        liveThrow: false,
      );
      if (!mounted) return;
      if (outcome == null) {
        setState(() => _startingCatchUp = false);
        return;
      }

      session.applyRoundResult(outcome);

      // Cas limite : la partie se termine pendant le rattrapage.
      if (session.isOver) {
        await _finishDuringCatchUp(session, roundsPlayed: i);
        return;
      }
    }

    if (!mounted) return;
    setState(() => _startingCatchUp = false);
    _launch(session);
  }

  // ── Championnat ────────────────────────────────────────────

  Future<void> _chooseChampionshipMode() async {
    HapticFeedback.selectionClick();
    final choice = await showChampionshipModeSheet(
      context,
      playerCount: _controllers.length,
      current: _newChampionship,
    );
    if (choice == null || !mounted) return;

    final existing = choice.existing;
    if (existing != null) {
      // Même équipe que d'habitude : on passe à la confirmation des présents.
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ChampionshipLaunchPage(
          championshipId: existing.id,
          initialTheme: widget.theme,
          initialAperoMode: _aperoMode,
        ),
      ));
      return;
    }
    setState(() {
      _newChampionship = choice.newChampionship;
      _championshipRequestId = newUuidV4();
    });
  }

  /// Nom → participants → création → lancement : cette partie est la manche 1.
  Future<void> _startNewChampionship(List<String> names) async {
    final identity = _newChampionship!;
    if (names.map((n) => n.toLowerCase()).toSet().length != names.length) {
      showTouchlySnack(context, ChampionshipException.messageFor('championship_duplicate_players'), error: true);
      return;
    }
    setState(() => _creatingChampionship = true);
    try {
      final championship = await ChampionshipRepository.instance.create(
        name: identity.name,
        emoji: identity.emoji,
        colorIndex: identity.colorIndex,
        players: names,
        requestId: _championshipRequestId,
      );
      if (!mounted) return;
      final draft = ChampionshipLauncher.draftFor(
        championship,
        present: championship.players,
        isMix: false,
        theme: widget.theme,
      );
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ChampionshipLauncher.gamePage(draft: draft, theme: widget.theme, aperoMode: _aperoMode),
      ));
    } on ChampionshipException catch (e) {
      if (mounted) showTouchlySnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _creatingChampionship = false);
    }
  }

  void _launch(GameSessionController session) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => GamePlayPage(
          theme: widget.theme,
          session: session,
          startQuestionIndex: widget.catchUpRounds,
        ),
      ),
    );
  }

  Future<void> _finishDuringCatchUp(GameSessionController session, {required int roundsPlayed}) async {
    final repo = EconomyRepository.instance;
    final sessionId = await repo.startGameSession(widget.theme.id);
    final reward = sessionId == null
        ? null
        : await repo.finishGameSession(sessionId,
            questionsPlayed: roundsPlayed, demoQuestions: widget.catchUpRounds);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => GameOverPage(
          theme: widget.theme,
          session: session,
          reward: reward,
          questionsPlayed: roundsPlayed,
          targetQuestions: reward?.target ?? 15,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TouchlyBackground(
        child: SafeArea(
          child: ResponsiveWidth(
            maxWidth: TouchlyBreakpoints.reading,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(anim), child: child),
              ),
              child: _showPlan ? _planStep() : _namesStep(),
            ),
          ),
        ),
      ),
    );
  }

  /// Étape 2 : plan de table, puis lancement.
  Widget _planStep() => SeatingPlanView(
        key: const ValueKey('plan'),
        names: _names,
        badge: '${widget.theme.emoji} ${widget.theme.name}',
        confirmLabel: _startLabel,
        confirmIcon: _startIcon,
        loading: _startingCatchUp || _creatingChampionship,
        onBack: (order) => setState(() {
          _applySeating(order);
          _showPlan = false;
        }),
        onConfirm: (order) {
          setState(() => _applySeating(order));
          _start();
        },
      );

  /// Étape 1 : saisie des joueurs.
  Widget _namesStep() {
    return Column(
            key: const ValueKey('names'),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                child: Row(
                  children: [
                    const TouchlyBackButton(),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('Qui joue ce soir ?',
                          style: TextStyle(fontFamily: TouchlyFonts.card,
                              color: TouchlyColors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))])),
                    ),
                    Flexible(
                      child: StickerBadge(
                        label: '${widget.theme.emoji} ${widget.theme.name}',
                        color: TouchlyColors.cardBlue,
                        fontSize: 11,
                        angle: 0.03,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.catchUpRounds > 0
                        ? 'Ajoute les joueurs, puis on rattrape les ${widget.catchUpRounds} manches jouées en démo'
                        : 'Ajoute entre 2 et 8 joueurs pour commencer',
                    style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 6, 24, 0),
                child: _SeatingHint(),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: _controllers.length,
                  itemBuilder: (context, index) => _PlayerInputTile(
                    key: ValueKey(_controllers[index]),
                    index: index,
                    controller: _controllers[index],
                    canRemove: _controllers.length > _minPlayers,
                    onRemove: () => _removePlayer(index),
                    onChanged: () => setState(() {}),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: GestureDetector(
                  onTap: _controllers.length < _maxPlayers ? _addPlayer : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: TouchlyColors.ink.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: TouchlyColors.yellow.withOpacity(_controllers.length < _maxPlayers ? 0.9 : 0.25),
                        width: 2.5,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_rounded,
                            size: 18,
                            color: _controllers.length < _maxPlayers
                                ? TouchlyColors.yellow
                                : TouchlyColors.textSub.withOpacity(0.4)),
                        const SizedBox(width: 8),
                        Text('Ajouter un joueur',
                            style: TextStyle(
                                fontFamily: TouchlyFonts.display,
                                color: _controllers.length < _maxPlayers
                                    ? TouchlyColors.yellow
                                    : TouchlyColors.textSub.withOpacity(0.4),
                                fontSize: 16)),
                      ],
                    ),
                  ),
                ),
              ),
              if (_offerChampionship)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                  child: ChampionshipModeTile(
                    newChampionship: _newChampionship,
                    onTap: _chooseChampionshipMode,
                    onClear: () => setState(() => _newChampionship = null),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                child: _AperoToggle(
                  value: _aperoMode,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _aperoMode = v);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: StickerButton(
                  label: 'Suivant : plan de table',
                  icon: Icons.event_seat_rounded,
                  height: 58,
                  onTap: _canStart ? _openPlan : null,
                ),
              ),
            ],
          );
  }
}

/// Rappel : l'ordre de saisie = l'ordre autour de la table (sert à
/// trouver les voisins de gauche et de droite pour les cartes Chance).
class _SeatingHint extends StatelessWidget {
  const _SeatingHint();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: touchlyGlass(radius: 16),
        child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('🔃', style: TextStyle(fontSize: 15)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Saisis les joueurs dans l\'ordre où ils sont assis, en tournant dans le sens des '
              'aiguilles d\'une montre. Tu pourras vérifier et changer les places sur le plan de table.',
              style: TextStyle(color: TouchlyColors.white, fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}

class _PlayerInputTile extends StatelessWidget {
  final int index;
  final TextEditingController controller;
  final bool canRemove;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  const _PlayerInputTile({
    super.key,
    required this.index,
    required this.controller,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final color = TouchlyColors.avatarPalette[index % TouchlyColors.avatarPalette.length];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: touchlyGlass(radius: 18),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: touchlySticker(color: color, shape: BoxShape.circle, borderWidth: 2, depth: 2),
              child: Center(
                child: Text('${index + 1}',
                    style: TextStyle(
                        fontFamily: TouchlyFonts.display, color: TouchlyColors.onColor(color), fontSize: 17)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: (_) => onChanged(),
                cursorColor: TouchlyColors.yellow,
                style: const TextStyle(
                    fontFamily: TouchlyFonts.card,
                    color: TouchlyColors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Nom du joueur ${index + 1}',
                  hintStyle: TextStyle(color: TouchlyColors.textSub.withOpacity(0.6), fontWeight: FontWeight.w600),
                ),
              ),
            ),
            if (canRemove)
              GestureDetector(
                onTap: onRemove,
                child: Icon(Icons.close_rounded,
                    color: TouchlyColors.textSub.withOpacity(0.8), size: 20),
              ),
          ],
        ),
      ),
    );
  }
}

/// Interrupteur "Mode Apéro".
class _AperoToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _AperoToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: touchlySticker(
          color: value ? TouchlyColors.yellow : Colors.white,
          radius: 18,
          depth: value ? 2 : 3.5,
        ),
        child: Row(children: [
          const Text('🍻', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Mode Apéro',
                  style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.ink, fontSize: 16, fontWeight: FontWeight.w800)),
              SizedBox(height: 2),
              Text('Le gagnant de chaque manche distribue une gorgée',
                  style: TextStyle(color: TouchlyColors.ink, fontSize: 12)),
            ]),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: TouchlyColors.yellow,
            activeTrackColor: TouchlyColors.ink,
          ),
        ]),
      ),
    );
  }
}
