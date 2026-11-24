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

/// Saisie des joueurs, choix du mode Apéro, puis lancement de la partie.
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

  bool get _canStart =>
      !_startingCatchUp &&
      !_creatingChampionship &&
      _controllers.length >= _minPlayers &&
      _controllers.every((c) => c.text.trim().isNotEmpty);

  Future<void> _start() async {
    if (!_canStart) return;
    HapticFeedback.mediumImpact();
    final names = _controllers.map((c) => c.text.trim()).toList();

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
      body: Container(
        decoration: const BoxDecoration(gradient: TouchlyColors.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 24, 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: TouchlyColors.white, size: 18),
                    ),
                    const Expanded(
                      child: Text('Qui joue ce soir ?',
                          style: TextStyle(
                              color: TouchlyColors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900)),
                    ),
                    Text('${widget.theme.emoji} ${widget.theme.name}',
                        style: const TextStyle(
                            color: TouchlyColors.textSub, fontSize: 12.5, fontWeight: FontWeight.w700)),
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
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withOpacity(
                            _controllers.length < _maxPlayers ? 0.15 : 0.05),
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
                                color: _controllers.length < _maxPlayers
                                    ? TouchlyColors.yellow
                                    : TouchlyColors.textSub.withOpacity(0.4),
                                fontSize: 14,
                                fontWeight: FontWeight.w800)),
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
                child: GestureDetector(
                  onTap: _start,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: double.infinity,
                    height: 58,
                    decoration: BoxDecoration(
                      gradient: _canStart ? TouchlyColors.primaryButtonGradient : null,
                      color: _canStart ? null : Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: _canStart
                          ? [
                        BoxShadow(
                            color: TouchlyColors.yellow.withOpacity(0.4),
                            blurRadius: 26,
                            offset: const Offset(0, 8)),
                      ]
                          : null,
                    ),
                    child: Center(
                      child: _startingCatchUp || _creatingChampionship
                          ? const SizedBox(
                        width: 22, height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: TouchlyColors.yellow),
                      )
                          : Text(
                          widget.startLabel ??
                              (widget.catchUpRounds > 0
                                  ? '🔁  Rattraper les manches démo'
                                  : _offerChampionship && _newChampionship != null
                                      ? '🏆  Lancer la manche 1'
                                      : '🚀  Lancer la partie'),
                          style: TextStyle(
                              color: _canStart
                                  ? TouchlyColors.navy
                                  : TouchlyColors.textSub.withOpacity(0.5),
                              fontSize: 16,
                              fontWeight: FontWeight.w900)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3), width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(0.2),
                border: Border.all(color: color.withOpacity(0.5), width: 1.5),
              ),
              child: Center(
                child: Text('${index + 1}',
                    style: TextStyle(
                        color: color, fontWeight: FontWeight.w900, fontSize: 15)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: (_) => onChanged(),
                style: const TextStyle(
                    color: TouchlyColors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Nom du joueur ${index + 1}',
                  hintStyle: TextStyle(color: TouchlyColors.textSub.withOpacity(0.5)),
                ),
              ),
            ),
            if (canRemove)
              GestureDetector(
                onTap: onRemove,
                child: Icon(Icons.close_rounded,
                    color: TouchlyColors.textSub.withOpacity(0.6), size: 18),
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
        decoration: BoxDecoration(
          color: value ? TouchlyColors.amber.withOpacity(0.16) : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: value ? TouchlyColors.amber.withOpacity(0.6) : Colors.white.withOpacity(0.12),
          ),
        ),
        child: Row(children: [
          const Text('🍻', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Mode Apéro',
                  style: TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
              SizedBox(height: 2),
              Text('Le gagnant de chaque manche distribue une gorgée',
                  style: TextStyle(color: TouchlyColors.textSub, fontSize: 11.5)),
            ]),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: TouchlyColors.navy,
            activeTrackColor: TouchlyColors.amber,
          ),
        ]),
      ),
    );
  }
}
