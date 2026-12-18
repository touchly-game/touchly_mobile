import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/models/question.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/adult_content_gate.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/widgets/game_reward_bar.dart';
import 'package:touchly/features/game/controllers/game_flow_controller.dart';
import 'package:touchly/features/game/controllers/game_session_controller.dart';
import 'package:touchly/features/game/models/game_end_info.dart';
import 'package:touchly/features/game/models/preset_question_set.dart';
import 'package:touchly/features/game/pages/game_over_page.dart';
import 'package:touchly/features/game/widgets/apero_overlay.dart';
import 'package:touchly/features/game/widgets/end_of_round_sheet.dart';
import 'package:touchly/features/game/widgets/physical_card.dart';
import 'package:touchly/features/game/widgets/round_events_zone.dart';
import 'package:touchly/features/game/widgets/score_floating_handle.dart';

// ─────────────────────────────────────────────
//  Design tokens Touchly
// ─────────────────────────────────────────────
const _textPrimary   = TouchlyColors.white;
const _textSub       = TouchlyColors.textSub;

// ─────────────────────────────────────────────
//  GamePlayPage — Maître du jeu
//  Une partie = 15 questions maximum (EconomyRules.questionsPerGame).
//  Elle s'arrête plus tôt si un joueur gagne (5 points ou dernier en jeu).
// ─────────────────────────────────────────────
class GamePlayPage extends StatefulWidget {
  final AppTheme theme;
  final GameSessionController session;

  /// Questions déjà jouées en démo (reprise à la question 4) : 0 ou 3.
  final int startQuestionIndex;

  /// Questions préparées à l'avance (Touchly Mix). Si null, le moteur
  /// charge les questions débloquées de [theme] comme d'habitude.
  final PresetQuestionSet? presetQuestions;

  /// Écran à ouvrir sur "Rejouer" en fin de partie (par défaut : saisie
  /// des joueurs pour le même thème).
  final WidgetBuilder? replayBuilder;

  /// Texte du bouton "Rejouer" en fin de partie.
  final String? replayLabel;

  /// Bloc ajouté à l'écran de fin de partie (ex. : manche de championnat).
  final GameEndBuilder? endExtraBuilder;

  /// Petit badge affiché à côté du thème (ex. : "🏆 Manche 3 · x1.2").
  final String? contextBadge;

  const GamePlayPage({
    super.key,
    required this.theme,
    required this.session,
    this.startQuestionIndex = 0,
    this.presetQuestions,
    this.replayBuilder,
    this.replayLabel,
    this.endExtraBuilder,
    this.contextBadge,
  });

  @override
  State<GamePlayPage> createState() => _GamePlayPageState();
}

class _GamePlayPageState extends State<GamePlayPage> with TickerProviderStateMixin {
  final _repo = EconomyRepository.instance;

  List<Question> _questions = [];
  int _index = 0;
  bool _loading = true;
  bool _gameEnded = false;
  bool _roundBusy = false;
  String? _sessionId;

  late final GameFlowController _flow;
  late final AnimationController _slideCtrl;
  late final Animation<Offset> _slideAnim;

  /// Questions jouées en démo, comptées dans la partie.
  int get _demoOffset => widget.startQuestionIndex;

  /// Nombre de questions prévues pour cette partie (≤ 15).
  /// En Touchly Mix, c'est le serveur qui le fixe (points proportionnels).
  int get _target => _mixTarget ?? (_demoOffset + _questions.length);

  /// Touchly Mix : nombre de questions prévues, fixé par le serveur.
  int? _mixTarget;

  bool get _isMix => widget.presetQuestions?.isMix ?? false;

  /// Questions déjà terminées (manche en cours non comprise).
  int get _played => _demoOffset + _index;

  @override
  void initState() {
    super.initState();
    _flow = GameFlowController()..addListener(_onChange);
    // Les exclusions "touché avant le GO" modifient l'affichage.
    widget.session.addListener(_onChange);

    _slideCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
    _slideAnim = Tween<Offset>(begin: const Offset(1.0, 0), end: Offset.zero)
        .animate(CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic));

    _loadQuestions();
  }

  @override
  void dispose() {
    _flow.removeListener(_onChange);
    _flow.dispose();
    widget.session.removeListener(_onChange);
    _slideCtrl.dispose();
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  /// Thème 18+ (partie classique ou dans un mix) : la déclaration de
  /// majorité est exigée avant de charger la moindre question.
  bool get _hasAdultContent =>
      widget.theme.isAdult || (widget.presetQuestions?.originThemes.values.any((t) => t.isAdult) ?? false);

  Future<void> _loadQuestions() async {
    if (_hasAdultContent) {
      await WidgetsBinding.instance.endOfFrame; // écran prêt avant d'ouvrir une fenêtre
      if (!mounted) return;
      final ok = await AdultContentGate.ensure(context, theme: widget.theme);
      if (!mounted) return;
      if (!ok) {
        Navigator.of(context).pop();
        return;
      }
    }
    final preset = widget.presetQuestions;
    if (preset != null) {
      if (preset.isMix) {
        final start = await _repo.startMixGameSession(preset.mixThemeIds);
        _sessionId = start?.sessionId;
        _mixTarget = start?.target;
        if (start != null && start.target != preset.questions.length) {
          debugPrint('Touchly Mix : ${preset.questions.length} questions préparées, '
              '${start.target} prévues par le serveur.');
        }
      } else {
        _sessionId = await _repo.startGameSession(preset.sessionThemeId);
      }
      if (!mounted) return;
      setState(() {
        _questions = preset.questions.take(EconomyRules.questionsPerGame).toList();
        _index = 0;
        _loading = false;
      });
      if (_questions.isNotEmpty) {
        _slideCtrl.forward();
        _flow.startQuestionFlow(SpokenQuestion.fromQuestion(_questions.first));
      }
      return;
    }

    try {
      final results = await Future.wait([
        _repo.fetchPlayableQuestions(widget.theme.id),
        _repo.startGameSession(widget.theme.id),
      ]);
      final all = results[0] as List<Question>;
      _sessionId = results[1] as String?;

      // Reprise de démo : on ne rejoue pas les questions de la démo.
      var pool = _demoOffset > 0 ? all.where((q) => !q.isDemo).toList() : [...all];
      if (pool.isEmpty) pool = [...all];
      pool.shuffle();

      final count = math.min(
        math.max(EconomyRules.questionsPerGame - _demoOffset, 1),
        pool.length,
      );

      if (!mounted) return;
      setState(() {
        _questions = pool.take(count).toList();
        _index = 0;
        _loading = false;
      });

      if (_questions.isNotEmpty) {
        _slideCtrl.forward();
        _flow.startQuestionFlow(SpokenQuestion.fromQuestion(_questions.first));
      }
    } catch (e) {
      debugPrint('Error loading questions: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _nextQuestion() async {
    if (!mounted || _gameEnded || _roundBusy) return;
    _roundBusy = true;
    HapticFeedback.lightImpact();

    try {
      final outcome = await showEndOfRoundSheet(context, controller: widget.session, announce: _flow.announce);
      if (!mounted || outcome == null) return;

      widget.session.applyRoundResult(outcome);

      // Mode Apéro : le gagnant de la manche distribue une gorgée.
      final roundWinner = widget.session.playerById(outcome.correctPlayerId);
      if (widget.session.aperoMode && roundWinner != null) {
        _flow.announce('${roundWinner.name} distribue une gorgée !');
        await showAperoOverlay(context, winnerName: roundWinner.name);
        if (!mounted) return;
      }

      final isLastQuestion = _index >= _questions.length - 1;
      if (widget.session.isOver || isLastQuestion) {
        await _endGame(questionsPlayed: _played + 1);
        return;
      }

      _slideCtrl.reset();
      setState(() => _index++);
      _slideCtrl.forward();
      _flow.startQuestionFlow(SpokenQuestion.fromQuestion(_questions[_index]));
    } finally {
      _roundBusy = false;
    }
  }

  Future<void> _endGame({required int questionsPlayed}) async {
    _gameEnded = true;
    _flow.stop();

    final reward = _sessionId == null
        ? null
        : await _repo.finishGameSession(
            _sessionId!,
            questionsPlayed: questionsPlayed,
            demoQuestions: _demoOffset,
          );
    if (!mounted) return;

    final extra = widget.endExtraBuilder;
    final info = GameEndInfo(
      theme: widget.theme,
      session: widget.session,
      questionsPlayed: questionsPlayed,
      serverSessionId: _sessionId,
    );

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => GameOverPage(
          theme: widget.theme,
          session: widget.session,
          reward: reward,
          questionsPlayed: questionsPlayed,
          targetQuestions: _target,
          proportionalReward: _isMix,
          replayBuilder: widget.replayBuilder,
          replayLabel: widget.replayLabel,
          extraBuilder: extra == null ? null : (ctx) => extra(ctx, info),
        ),
      ),
    );
  }

  void _revealAnswer() {
    HapticFeedback.mediumImpact();
    _flow.revealNow();
  }

  void _skipIntro() {
    HapticFeedback.selectionClick();
    _flow.skipToAnswering();
  }

  /// Un joueur a lancé avant le GO : une fois exclu, on relit la question
  /// pour les autres (lecture, réponses, puis « 3, 2, 1, Go ! »).
  void _replayQuestion() {
    HapticFeedback.mediumImpact();
    _flow.replayQuestion();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _FullScreenLoader();

    if (_questions.isEmpty) {
      return _FullScreenMessage(
        emoji: '😢',
        title: 'Aucune question',
        subtitle: 'Ce thème n\'a pas encore de questions disponibles.',
        actionLabel: 'Retour',
        onAction: () => Navigator.pop(context),
      );
    }

    final q = _questions[_index];
    final state = _flow.state;
    final canReveal = state == GameFlowState.answering || state == GameFlowState.timeUp;
    final origin = widget.presetQuestions?.originOf(q);

    // La zone "touché avant le GO" est visible pendant toute la manche.
    // Au reveal, on ne la garde que si des joueurs sont déjà exclus.
    final showRoundEvents =
        state != GameFlowState.revealing || widget.session.excludedThisRound.isNotEmpty;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _showExitDialog(context);
      },
      child: Scaffold(
        body: TouchlyBackground(
          child: Stack(
            children: [
              SafeArea(
                child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.wide,
                child: Column(
                  children: [
                    _GameTopBar(
                      theme: widget.theme,
                      current: _played + 1,
                      total: _target,
                      played: _played,
                      difficulty: q.difficulty,
                      aperoMode: widget.session.aperoMode,
                      contextBadge: widget.contextBadge,
                      proportionalReward: _isMix,
                      onExit: () => _showExitDialog(context),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _StepIndicator(
                          state: state, readingIndex: _flow.readingIndex, countdown: _flow.countdownValue),
                    ),
                    Expanded(
                      child: SlideTransition(
                        position: _slideAnim,
                        child: GameStageLayout(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 96),
                          card: PhysicalQuestionCard(
                                key: ValueKey('card-${q.id}'),
                                number: _played + 1,
                                question: q.questionText,
                                answers: [q.answerA, q.answerB, q.answerC],
                                correctLetter: q.correctAnswer,
                                showAnswers: true,
                                answersShown: _flow.answersShown,
                                revealed: state == GameFlowState.revealing,
                                readingIndex: _flow.readingIndex,
                                tag: origin == null ? null : _OriginThemeTag(theme: origin),
                                overlay: state == GameFlowState.countdown
                                    ? GoBurst(label: countdownLabel(_flow.countdownValue))
                                    : null,
                              ),
                          controls: [

                              if (state == GameFlowState.readingQuestion)
                                ReadingAloudBar(
                                  label: (_flow.readingIndex ?? -1) < 0
                                      ? 'La voix lit la question…'
                                      : 'La voix lit les réponses…',
                                  onSkip: _skipIntro,
                                ),
                              if (state == GameFlowState.answering)
                                FuseTimerBar(
                                  secondsLeft: _flow.secondsLeft,
                                  progress: _flow.answerProgress,
                                ),
                              if (state == GameFlowState.timeUp) const TimeUpSticker(),

                              if (state == GameFlowState.revealing && q.hasAnecdote) ...[
                                const SizedBox(height: 4),
                                AnecdoteSticker(
                                  key: ValueKey('anecdote-${q.id}'),
                                  anecdote: q.anecdote!,
                                  source: q.anecdoteSource,
                                  sourceUrl: q.anecdoteSourceUrl,
                                ),
                              ],

                              if (showRoundEvents) ...[
                                const SizedBox(height: 14),
                                RoundEventsZone(
                                  controller: widget.session,
                                  onReplayQuestion: _flow.canReplayQuestion ? _replayQuestion : null,
                                ),
                              ],

                              if (state == GameFlowState.revealing) ...[
                                const SizedBox(height: 18),
                                StickerButton(
                                  label: _index >= _questions.length - 1
                                      ? 'Fin de la partie'
                                      : 'Manche suivante',
                                  icon: _index >= _questions.length - 1
                                      ? Icons.flag_rounded
                                      : Icons.arrow_forward_rounded,
                                  color: TouchlyColors.cardGreen,
                                  textColor: Colors.white,
                                  onTap: _nextQuestion,
                                ),
                              ] else if (canReveal) ...[
                                const SizedBox(height: 18),
                                StickerButton(
                                  label: 'Voir la bonne réponse',
                                  icon: Icons.visibility_rounded,
                                  onTap: _revealAnswer,
                                ),
                              ],
                            ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ),

              // ── Badge flottant "Scores" — toujours accessible ──
              Positioned(
                bottom: 24,
                right: 20,
                child: SafeArea(child: ScoreFloatingHandle(controller: widget.session, announce: _flow.announce)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showExitDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quitter la partie ?'),
        content: const Text('La progression et les points de cette partie seront perdus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Continuer'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _flow.stop();
              Navigator.pop(context);
            },
            child: const Text('Quitter', style: TextStyle(color: TouchlyColors.error)),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Barre du haut : thème, question N/15, paliers de points
// ─────────────────────────────────────────────
class _GameTopBar extends StatelessWidget {
  final AppTheme theme;
  final int current;
  final int total;
  final int played;
  final int difficulty;
  final bool aperoMode;
  final String? contextBadge;
  final bool proportionalReward;
  final VoidCallback onExit;

  const _GameTopBar({
    required this.theme,
    required this.current,
    required this.total,
    required this.played,
    required this.difficulty,
    required this.aperoMode,
    this.contextBadge,
    this.proportionalReward = false,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Column(children: [
        Row(children: [
          Pressable(
            onTap: onExit,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TouchlyColors.ink.withOpacity(0.35),
                border: Border.all(color: Colors.white.withOpacity(0.85), width: 2),
                boxShadow: const [BoxShadow(color: Color(0x8C000000), offset: Offset(0, 3))],
              ),
              child: const Icon(Icons.close_rounded, color: _textPrimary, size: 21),
            ),
          ),
          const SizedBox(width: 10),
          ThemeThumb(theme: theme, size: 38, radius: 12),
          const SizedBox(width: 9),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(theme.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: TouchlyFonts.card,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                    fontSize: 15.5,
                    shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
                  )),
              const SizedBox(height: 2),
              Row(children: [
                ...List.generate(3, (i) => Icon(
                      Icons.star_rounded, size: 14,
                      color: i < difficulty ? TouchlyColors.brandYellow : Colors.white.withOpacity(0.22),
                    )),
                if (aperoMode) ...[
                  const SizedBox(width: 6),
                  const Text('🍻', style: TextStyle(fontSize: 13)),
                ],
              ]),
            ]),
          ),
          StickerBadge(label: '$current / $total', fontSize: 15, angle: 0.03),
        ]),
        if (contextBadge != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: StickerBadge(label: contextBadge!, color: TouchlyColors.cardBlue, fontSize: 11.5),
          ),
        ],
        const SizedBox(height: 10),
        GameRewardBar(played: played, target: total, proportional: proportionalReward),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  Widgets
// ─────────────────────────────────────────────

class _StepIndicator extends StatelessWidget {
  final GameFlowState state;
  final int? readingIndex;
  final int? countdown;
  const _StepIndicator({required this.state, this.readingIndex, this.countdown});

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case GameFlowState.readingQuestion:
        return GameStepChip(
          label: (readingIndex ?? -1) < 0 ? 'Écoutez la question' : 'Écoutez les réponses',
          icon: Icons.record_voice_over_rounded,
          color: Colors.white,
        );
      case GameFlowState.countdown:
        return GameStepChip(
            label: countdown == 0 ? 'Go !' : 'Prêts ?', icon: Icons.bolt_rounded, color: TouchlyColors.brandYellow);
      case GameFlowState.answering:
        return const GameStepChip(
            label: 'Tapez la bonne carte !', icon: Icons.back_hand_rounded, color: TouchlyColors.brandYellow);
      case GameFlowState.timeUp:
        return const GameStepChip(label: 'Temps écoulé !', icon: Icons.alarm_rounded, color: TouchlyColors.brandRed);
      case GameFlowState.revealing:
        return const GameStepChip(
            label: 'Réponse révélée', icon: Icons.visibility_rounded, color: TouchlyColors.cardGreen);
      case GameFlowState.idle:
        return const SizedBox(height: 26);
    }
  }
}

/// Petit indicateur du thème d'origine d'une question (Touchly Mix).
class _OriginThemeTag extends StatelessWidget {
  final AppTheme theme;
  const _OriginThemeTag({required this.theme});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: StickerBadge(
        key: ValueKey(theme.id),
        label: '${theme.emoji} ${theme.name.toUpperCase()}',
        color: TouchlyColors.cardBlue,
        fontSize: 11,
        angle: -0.03,
      ),
    );
  }
}

class _FullScreenLoader extends StatelessWidget {
  const _FullScreenLoader();
  @override
  Widget build(BuildContext context) => const GameFullScreen(
        child: Center(
          child: SizedBox(width: 38, height: 38,
              child: CircularProgressIndicator(strokeWidth: 3, color: TouchlyColors.brandYellow)),
        ),
      );
}

class _FullScreenMessage extends StatelessWidget {
  final String emoji, title, subtitle, actionLabel;
  final VoidCallback onAction;

  const _FullScreenMessage({
    required this.emoji, required this.title, required this.subtitle,
    required this.actionLabel, required this.onAction,
  });

  @override
  Widget build(BuildContext context) => GameFullScreen(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(emoji, style: const TextStyle(fontSize: 64)),
              const SizedBox(height: 14),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: TouchlyFonts.card,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                    fontSize: 22,
                  shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
                  )),
              const SizedBox(height: 6),
              Text(subtitle, style: const TextStyle(color: _textSub, fontSize: 14.5),
                  textAlign: TextAlign.center),
              const SizedBox(height: 28),
              StickerButton(label: actionLabel, icon: Icons.arrow_back_rounded, color: Colors.white, onTap: onAction),
            ]),
          ),
        ),
      );
}
