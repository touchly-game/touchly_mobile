import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/models/question.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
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
import 'package:touchly/features/game/widgets/round_events_zone.dart';
import 'package:touchly/features/game/widgets/score_floating_handle.dart';
import 'package:url_launcher/url_launcher.dart';

// ─────────────────────────────────────────────
//  Design tokens Touchly
// ─────────────────────────────────────────────
const _bgLight       = TouchlyColors.bgLight;
const _yellow        = TouchlyColors.yellow;
const _navy          = TouchlyColors.navy;
const _textPrimary   = TouchlyColors.white;
const _textSub       = TouchlyColors.textSub;
const _correct       = TouchlyColors.correct;
const _answerA       = TouchlyColors.answerA;
const _answerB       = TouchlyColors.answerB;
const _answerC       = TouchlyColors.answerC;
const _warn          = TouchlyColors.warn;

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
  int get _target => _demoOffset + _questions.length;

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

  Future<void> _loadQuestions() async {
    final preset = widget.presetQuestions;
    if (preset != null) {
      _sessionId = await _repo.startGameSession(preset.sessionThemeId);
      if (!mounted) return;
      setState(() {
        _questions = preset.questions.take(EconomyRules.questionsPerGame).toList();
        _index = 0;
        _loading = false;
      });
      if (_questions.isNotEmpty) {
        _slideCtrl.forward();
        _flow.startQuestionFlow(_questions.first.questionText);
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
        _flow.startQuestionFlow(_questions.first.questionText);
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
      final outcome = await showEndOfRoundSheet(context, controller: widget.session);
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
      _flow.startQuestionFlow(_questions[_index].questionText);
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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _FullScreenLoader();

    if (_questions.isEmpty) {
      return _FullScreenMessage(
        emoji: '😢',
        title: 'Aucune question',
        subtitle: 'Ce thème n\'a pas encore de questions disponibles.',
        actionLabel: '← Retour',
        onAction: () => Navigator.pop(context),
      );
    }

    final q = _questions[_index];
    final state = _flow.state;
    final answersVisible = state == GameFlowState.answering ||
        state == GameFlowState.timeUp ||
        state == GameFlowState.revealing;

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
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(gradient: TouchlyColors.backgroundGradient),
          child: Stack(
            children: [
              Positioned(top: -60, right: -40,
                  child: Container(width: 200, height: 200,
                      decoration: BoxDecoration(shape: BoxShape.circle,
                          color: _yellow.withOpacity(0.07)))),
              Positioned(bottom: 80, left: -40,
                  child: Container(width: 160, height: 160,
                      decoration: BoxDecoration(shape: BoxShape.circle,
                          color: _bgLight.withOpacity(0.1)))),

              SafeArea(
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
                      onExit: () => _showExitDialog(context),
                    ),

                    _StepIndicator(state: state),

                    Expanded(
                      child: SlideTransition(
                        position: _slideAnim,
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
                          child: Column(
                            children: [
                              _QuestionCard(
                                question: q,
                                theme: widget.theme,
                                state: state,
                                origin: widget.presetQuestions?.originOf(q),
                              ),
                              const SizedBox(height: 16),

                              if (state == GameFlowState.readingQuestion)
                                _ReadingIndicator(onSkip: _skipIntro),

                              if (state == GameFlowState.countdown)
                                _CountdownDisplay(value: _flow.countdownValue),

                              if (!answersVisible) ...[
                                const SizedBox(height: 14),
                                RoundEventsZone(controller: widget.session),
                              ],

                              if (answersVisible) ...[
                                if (state == GameFlowState.answering)
                                  _AnswerTimerBar(
                                    secondsLeft: _flow.secondsLeft,
                                    progress: _flow.answerProgress,
                                  ),
                                if (state == GameFlowState.timeUp) const _TimeUpBanner(),
                                const SizedBox(height: 14),
                                ...['A', 'B', 'C'].map((letter) => Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: _AnswerCard(
                                        letter: letter,
                                        text: q.text(letter),
                                        isCorrect: letter == q.correctAnswer,
                                        isRevealed: state == GameFlowState.revealing,
                                      ),
                                    )),

                                if (state == GameFlowState.revealing && q.hasAnecdote)
                                  _AnecdoteCard(
                                    key: ValueKey('anecdote-${q.id}'),
                                    anecdote: q.anecdote!,
                                    source: q.anecdoteSource,
                                    sourceUrl: q.anecdoteSourceUrl,
                                  ),

                                if (showRoundEvents) ...[
                                  const SizedBox(height: 6),
                                  RoundEventsZone(controller: widget.session),
                                ],

                                const SizedBox(height: 16),
                                state == GameFlowState.revealing
                                    ? _ActionButton(
                                        label: _index >= _questions.length - 1
                                            ? '🏁  Fin de la partie'
                                            : '➡️  Manche suivante',
                                        color: _correct,
                                        onTap: _nextQuestion,
                                      )
                                    : _ActionButton(
                                        label: '👁️  Révéler la réponse',
                                        color: _yellow,
                                        textColor: _navy,
                                        onTap: _revealAnswer,
                                      ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Badge flottant "Scores" — toujours accessible ──
              Positioned(
                bottom: 24,
                right: 20,
                child: SafeArea(child: ScoreFloatingHandle(controller: widget.session)),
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
        backgroundColor: TouchlyColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Quitter la partie ?',
            style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w800)),
        content: const Text('La progression et les points de cette partie seront perdus.',
            style: TextStyle(color: _textSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Continuer',
                style: TextStyle(color: _yellow, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _flow.stop();
              Navigator.pop(context);
            },
            child: const Text('Quitter',
                style: TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w700)),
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
  final VoidCallback onExit;

  const _GameTopBar({
    required this.theme,
    required this.current,
    required this.total,
    required this.played,
    required this.difficulty,
    required this.aperoMode,
    this.contextBadge,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(children: [
        Row(children: [
          GestureDetector(
            onTap: onExit,
            child: Container(
              width: 38, height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
              ),
              child: const Icon(Icons.close_rounded, color: _textPrimary, size: 18),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(children: [
              Text(theme.emoji, style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(theme.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _textPrimary, fontSize: 14, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 6),
              ...List.generate(3, (i) => Icon(
                    Icons.star_rounded, size: 12,
                    color: i < difficulty ? _yellow : Colors.white.withOpacity(0.2),
                  )),
              if (aperoMode) ...[
                const SizedBox(width: 6),
                const Text('🍻', style: TextStyle(fontSize: 14)),
              ],
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _yellow.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _yellow.withOpacity(0.3), width: 1),
            ),
            child: Text('$current / $total',
                style: const TextStyle(color: _yellow, fontSize: 13, fontWeight: FontWeight.w900)),
          ),
        ]),
        if (contextBadge != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _yellow.withOpacity(0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _yellow.withOpacity(0.35)),
              ),
              child: Text(contextBadge!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _yellow, fontSize: 11, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
        const SizedBox(height: 10),
        GameRewardBar(played: played, target: total),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  Widgets
// ─────────────────────────────────────────────

class _StepIndicator extends StatelessWidget {
  final GameFlowState state;
  const _StepIndicator({required this.state});

  String get _label {
    switch (state) {
      case GameFlowState.readingQuestion: return 'Lecture de la question';
      case GameFlowState.countdown:       return 'Préparez-vous...';
      case GameFlowState.answering:       return 'Temps de réponse';
      case GameFlowState.timeUp:          return 'Temps écoulé !';
      case GameFlowState.revealing:       return 'Réponse révélée';
      default:                            return '';
    }
  }

  IconData get _icon {
    switch (state) {
      case GameFlowState.readingQuestion: return Icons.record_voice_over_rounded;
      case GameFlowState.countdown:       return Icons.timer_outlined;
      case GameFlowState.answering:       return Icons.edit_rounded;
      case GameFlowState.timeUp:          return Icons.alarm_rounded;
      case GameFlowState.revealing:       return Icons.visibility_rounded;
      default:                            return Icons.circle;
    }
  }

  Color get _color {
    switch (state) {
      case GameFlowState.readingQuestion: return _answerA;
      case GameFlowState.countdown:       return _yellow;
      case GameFlowState.answering:       return _correct;
      case GameFlowState.timeUp:          return _warn;
      case GameFlowState.revealing:       return _answerC;
      default:                            return _textSub;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: Container(
          key: ValueKey(state),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: _color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _color.withOpacity(0.25), width: 1),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(_icon, color: _color, size: 14),
            const SizedBox(width: 8),
            Text(_label, style: TextStyle(
              color: _color, fontSize: 12, fontWeight: FontWeight.w800,
            )),
          ]),
        ),
      ),
    );
  }
}

class _ReadingIndicator extends StatelessWidget {
  final VoidCallback onSkip;
  const _ReadingIndicator({required this.onSkip});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(children: [
        const _SpeakingWave(),
        const SizedBox(height: 14),
        const Text('Lecture de la question en cours...',
            style: TextStyle(color: _textSub, fontSize: 13,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: onSkip,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: const Text('Passer ⏭',
                style: TextStyle(color: _textSub, fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }
}

class _SpeakingWave extends StatefulWidget {
  const _SpeakingWave();
  @override
  State<_SpeakingWave> createState() => _SpeakingWaveState();
}

class _SpeakingWaveState extends State<_SpeakingWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (i) {
              final t = (_ctrl.value + i * 0.15) % 1.0;
              final h = 8 + (1 - (t - 0.5).abs() * 2) * 24;
              return Container(
                width: 4,
                height: h.clamp(8, 32),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: _answerA,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

class _CountdownDisplay extends StatelessWidget {
  final int? value;
  const _CountdownDisplay({required this.value});

  @override
  Widget build(BuildContext context) {
    final label = value == null ? '' : (value == 0 ? 'GO !' : '$value');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: anim,
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: Container(
            key: ValueKey(value),
            width: 140, height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: value == 0
                    ? [_correct, _correct.withOpacity(0.7)]
                    : [_yellow, const Color(0xFFFFB300)],
              ),
              boxShadow: [BoxShadow(
                color: (value == 0 ? _correct : _yellow).withOpacity(0.4),
                blurRadius: 32, offset: const Offset(0, 8),
              )],
            ),
            child: Center(
              child: Text(label, style: TextStyle(
                color: _navy,
                fontSize: value == 0 ? 32 : 56,
                fontWeight: FontWeight.w900,
              )),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnswerTimerBar extends StatelessWidget {
  final int secondsLeft;
  final double progress;
  const _AnswerTimerBar({required this.secondsLeft, required this.progress});

  Color get _color {
    if (secondsLeft <= 3) return const Color(0xFFEF4444);
    if (secondsLeft <= 7) return _warn;
    return _correct;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _color.withOpacity(0.25), width: 1),
      ),
      child: Row(children: [
        Container(
          width: 42, height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _color.withOpacity(0.15),
            border: Border.all(color: _color.withOpacity(0.4), width: 2),
          ),
          child: Center(
            child: Text('$secondsLeft', style: TextStyle(
              color: _color, fontSize: 16, fontWeight: FontWeight.w900,
            )),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Les joueurs répondent...',
                style: TextStyle(color: _textPrimary, fontSize: 13,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: Colors.white.withOpacity(0.1),
                valueColor: AlwaysStoppedAnimation<Color>(_color),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _TimeUpBanner extends StatelessWidget {
  const _TimeUpBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _warn.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _warn.withOpacity(0.3), width: 1),
      ),
      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.alarm_rounded, color: _warn, size: 18),
        SizedBox(width: 8),
        Text('Temps écoulé ! Révélation dans un instant...',
            style: TextStyle(color: _warn, fontSize: 13,
                fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final Question      question;
  final AppTheme      theme;
  final GameFlowState state;

  /// Thème d'origine de la question (Touchly Mix uniquement).
  final AppTheme?     origin;

  const _QuestionCard({
    required this.question,
    required this.theme,
    required this.state,
    this.origin,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _yellow.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _yellow.withOpacity(0.2), width: 1),
          ),
          child: const Text('QUESTION DU MAÎTRE', style: TextStyle(
            color: _yellow, fontSize: 10, fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          )),
        ),
        if (origin != null) ...[
          const SizedBox(height: 8),
          _OriginThemeTag(theme: origin!),
        ],
        const SizedBox(height: 16),
        Text(question.questionText, style: const TextStyle(
          color: _textPrimary, fontSize: 21, fontWeight: FontWeight.w800,
          height: 1.35, letterSpacing: -0.3,
        )),
      ]),
    );
  }
}

/// Petit indicateur du thème d'origine d'une question (Touchly Mix).
class _OriginThemeTag extends StatelessWidget {
  final AppTheme theme;
  const _OriginThemeTag({required this.theme});

  @override
  Widget build(BuildContext context) {
    final accent = theme.accentColor ?? TouchlyColors.accentFor(theme.name);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Container(
        key: ValueKey(theme.id),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: accent.withOpacity(0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withOpacity(0.45)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(theme.emoji, style: const TextStyle(fontSize: 11)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              theme.name.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color.lerp(accent, Colors.white, 0.45),
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  final String letter;
  final String text;
  final bool   isCorrect;
  final bool   isRevealed;

  const _AnswerCard({
    required this.letter,
    required this.text,
    required this.isCorrect,
    required this.isRevealed,
  });

  Color get _letterColor {
    switch (letter) {
      case 'A': return _answerA;
      case 'B': return _answerB;
      case 'C': return _answerC;
      default:  return _yellow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final showCorrect = isRevealed && isCorrect;
    final showWrong   = isRevealed && !isCorrect;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: showCorrect
            ? _correct.withOpacity(0.18)
            : showWrong
            ? Colors.white.withOpacity(0.03)
            : Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: showCorrect
              ? _correct.withOpacity(0.7)
              : showWrong
              ? Colors.white.withOpacity(0.05)
              : _letterColor.withOpacity(0.35),
          width: showCorrect ? 2 : 1,
        ),
        boxShadow: showCorrect
            ? [BoxShadow(color: _correct.withOpacity(0.25),
            blurRadius: 20, offset: const Offset(0, 6))]
            : null,
      ),
      child: Row(children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          width: 38, height: 38,
          decoration: BoxDecoration(
            color: showCorrect
                ? _correct.withOpacity(0.25)
                : showWrong
                ? Colors.white.withOpacity(0.04)
                : _letterColor.withOpacity(0.18),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: showCorrect
                  ? _correct.withOpacity(0.5)
                  : showWrong
                  ? Colors.white.withOpacity(0.08)
                  : _letterColor.withOpacity(0.4),
              width: 1,
            ),
          ),
          child: Center(
            child: showCorrect
                ? const Icon(Icons.check_rounded, color: _correct, size: 20)
                : Text(letter, style: TextStyle(
              color: showWrong
                  ? _textSub.withOpacity(0.4)
                  : _letterColor,
              fontSize: 15, fontWeight: FontWeight.w900,
            )),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(text, style: TextStyle(
            color: showWrong
                ? _textPrimary.withOpacity(0.35)
                : _textPrimary,
            fontSize: 15,
            fontWeight: showCorrect ? FontWeight.w800 : FontWeight.w600,
            height: 1.3,
          )),
        ),
        if (showCorrect) ...[
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _correct.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _correct.withOpacity(0.4), width: 1),
            ),
            child: const Text('BONNE\nRÉPONSE', textAlign: TextAlign.center,
                style: TextStyle(color: _correct, fontSize: 9,
                    fontWeight: FontWeight.w900, letterSpacing: 0.5, height: 1.3)),
          ),
        ],
      ]),
    );
  }
}

// ── Bloc anecdote — "Le saviez-vous ?" ──
// ── Bloc anecdote — "Le saviez-vous ?" ──
class _AnecdoteCard extends StatefulWidget {
  final String anecdote;
  final String? source;
  final String? sourceUrl;

  const _AnecdoteCard({
    super.key,
    required this.anecdote,
    this.source,
    this.sourceUrl,
  });

  @override
  State<_AnecdoteCard> createState() => _AnecdoteCardState();
}

class _AnecdoteCardState extends State<_AnecdoteCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _openSource() async {
    final url = widget.sourceUrl;
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Échec silencieux : pas critique, on ne bloque pas l'expérience de jeu.
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSource = widget.source != null && widget.source!.trim().isNotEmpty;
    final hasLink = widget.sourceUrl != null && widget.sourceUrl!.trim().isNotEmpty;

    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 4, bottom: 16),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _answerB.withOpacity(0.18),
                _answerB.withOpacity(0.08),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _answerB.withOpacity(0.35), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.6, end: 1.0),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.elasticOut,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _yellow.withOpacity(0.18),
                        border: Border.all(
                            color: _yellow.withOpacity(0.5), width: 1.5),
                      ),
                      child: const Center(
                        child: Text('💡', style: TextStyle(fontSize: 18)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _answerB.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'LE SAVAIS-TU ?',
                            style: TextStyle(
                              color: Color(0xFFE9D5FF),
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.anecdote,
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // ── Source — discrète, en bas de carte ──
              if (hasSource) ...[
                const SizedBox(height: 12),
                Container(
                  height: 1,
                  color: Colors.white.withOpacity(0.08),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: hasLink ? _openSource : null,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        hasLink ? Icons.link_rounded : Icons.info_outline_rounded,
                        size: 12,
                        color: _textSub.withOpacity(0.6),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Source : ${widget.source}',
                          style: TextStyle(
                            color: _textSub.withOpacity(0.75),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            decoration: hasLink
                                ? TextDecoration.underline
                                : TextDecoration.none,
                            decorationColor: _textSub.withOpacity(0.4),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String     label;
  final Color      color;
  final Color      textColor;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.color,
    this.textColor = _textPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity, height: 56,
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.5), width: 1.5),
          boxShadow: [BoxShadow(color: color.withOpacity(0.2),
              blurRadius: 20, offset: const Offset(0, 6))],
        ),
        child: Center(
          child: Text(label, style: TextStyle(
              color: color, fontSize: 16,
              fontWeight: FontWeight.w900, letterSpacing: 0.2)),
        ),
      ),
    );
  }
}

class _FullScreenLoader extends StatelessWidget {
  const _FullScreenLoader();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight, end: Alignment.bottomLeft,
          colors: [Color(0xFF1A5AE8), Color(0xFF0A2A6E), Color(0xFF060E30)],
        ),
      ),
      child: const Center(
        child: SizedBox(width: 36, height: 36,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: _yellow)),
      ),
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
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight, end: Alignment.bottomLeft,
          colors: [Color(0xFF1A5AE8), Color(0xFF0A2A6E), Color(0xFF060E30)],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(emoji, style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(color: _textPrimary,
                fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(subtitle, style: const TextStyle(color: _textSub, fontSize: 14),
                textAlign: TextAlign.center),
            const SizedBox(height: 28),
            _TlButton(label: actionLabel, onTap: onAction, primary: false),
          ]),
        ),
      ),
    ),
  );
}

class _TlButton extends StatelessWidget {
  final String       label;
  final VoidCallback onTap;
  final bool         primary;
  const _TlButton({required this.label, required this.onTap, required this.primary});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: double.infinity, height: 52,
      decoration: BoxDecoration(
        gradient: primary
            ? const LinearGradient(colors: [_yellow, Color(0xFFFFB300)])
            : null,
        color:    primary ? null : Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: primary
            ? null
            : Border.all(color: Colors.white.withOpacity(0.12), width: 1),
        boxShadow: primary
            ? [BoxShadow(color: _yellow.withOpacity(0.35),
            blurRadius: 20, offset: const Offset(0, 5))]
            : null,
      ),
      child: Center(
        child: Text(label, style: TextStyle(
            color: primary ? _navy : _textPrimary,
            fontSize: 15, fontWeight: FontWeight.w900)),
      ),
    ),
  );
}