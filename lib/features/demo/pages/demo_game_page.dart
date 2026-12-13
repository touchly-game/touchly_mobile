import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/services/demo_theme_memory.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/auth/pages/register_page.dart';
import 'package:touchly/features/game/controllers/game_flow_controller.dart';
import 'package:touchly/features/game/widgets/physical_card.dart';

// ─────────────────────────────────────────────
//  Design tokens Touchly
// ─────────────────────────────────────────────
const _yellow   = TouchlyColors.brandYellow;
const _white    = TouchlyColors.white;
const _textSub  = TouchlyColors.textSub;
const _correct  = TouchlyColors.cardGreen;
const _answerA  = TouchlyColors.cardRed;
const _answerB  = TouchlyColors.cardBlue;
const _answerC  = TouchlyColors.cardGreen;
// ─────────────────────────────────────────────

// ── Modèle ────────────────────────────────────
class _DemoQ {
  final String id, questionText, answerA, answerB, answerC, correctAnswer;
  final String? anecdote, anecdoteSource, anecdoteSourceUrl;
  const _DemoQ({
    required this.id, required this.questionText,
    required this.answerA, required this.answerB,
    required this.answerC, required this.correctAnswer,
    this.anecdote, this.anecdoteSource, this.anecdoteSourceUrl,
  });
  factory _DemoQ.fromMap(Map<String, dynamic> m) => _DemoQ(
    id: m['id'] as String,
    questionText: m['question_text'] as String,
    answerA: m['answer_a'] as String,
    answerB: m['answer_b'] as String,
    answerC: m['answer_c'] as String,
    correctAnswer: m['correct_answer'] as String,
    anecdote: m['anecdote'] as String?,
    anecdoteSource: m['anecdote_source'] as String?,
    anecdoteSourceUrl: m['anecdote_source_url'] as String?,
  );
  String text(String l) {
    switch (l) { case 'A': return answerA; case 'B': return answerB; default: return answerC; }
  }
}


// ─────────────────────────────────────────────
//  DemoGamePage
//  Même déroulé que la vraie partie (GameFlowController) :
//  question → réponses → « Go ! » → 5 s → bonne réponse → anecdote.
// ─────────────────────────────────────────────
class DemoGamePage extends StatefulWidget {
  final VoidCallback onUnlock; // → inscription

  /// ID du thème choisi dans le carrousel de l'onboarding.
  /// Si null, on retombe sur le premier thème actif disponible
  /// (comportement de secours, ne devrait pas arriver en pratique).
  final String? themeId;

  /// Nom du thème choisi, affiché dans la TopBar ("Mode Démo — Pokémon").
  final String? themeName;

  const DemoGamePage({
    super.key,
    required this.onUnlock,
    this.themeId,
    this.themeName,
  });

  @override
  State<DemoGamePage> createState() => _DemoGamePageState();
}

class _DemoGamePageState extends State<DemoGamePage> with TickerProviderStateMixin {
  static const _maxQ = 3;

  List<_DemoQ> _questions = [];
  int _idx = 0;
  bool _loading = true;
  bool _ended = false;
  String? _loadError;
  String _themeLabel = 'Mode Démo';

  late final GameFlowController _flow;

  // Animations
  late final AnimationController _slideCtrl;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();

    _themeLabel = widget.themeName != null && widget.themeName!.isNotEmpty
        ? 'Mode Démo — ${widget.themeName}'
        : 'Mode Démo';

    // Mémorise le thème dès le lancement de la démo — même si
    // l'utilisateur quitte avant la fin, on saura quel thème lui
    // proposer de reprendre une fois inscrit/connecté.
    if (widget.themeId != null) {
      DemoThemeMemory.save(widget.themeId!);
    }

    _flow = GameFlowController()..addListener(_onChange);

    _slideCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
    _slideAnim = Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
        .animate(CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic));

    _loadQuestions();
  }

  @override
  void dispose() {
    _flow.removeListener(_onChange);
    _flow.dispose();
    _slideCtrl.dispose();
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  SpokenQuestion _spoken(_DemoQ q) => SpokenQuestion(
        question: q.questionText,
        answers: [q.answerA, q.answerB, q.answerC],
        correctLetter: q.correctAnswer,
        anecdote: q.anecdote,
      );

  // ── Chargement ────────────────────────────────
  Future<void> _loadQuestions() async {
    try {
      String? themeId = widget.themeId;

      // Filet de sécurité si jamais aucun thème n'a été transmis
      // (ne devrait pas arriver depuis le carrousel de l'onboarding).
      if (themeId == null) {
        final fallback = await Supabase.instance.client
            .from('themes')
            .select('id, name')
            .eq('is_active', true)
            .limit(1) as List;
        if (fallback.isNotEmpty) {
          themeId = fallback.first['id'] as String;
          if (_themeLabel == 'Mode Démo') {
            _themeLabel = 'Mode Démo — ${fallback.first['name']}';
          }
        }
      }

      if (themeId == null) { _setError('Aucun thème disponible.'); return; }

      List<_DemoQ> parse(List rows) =>
          rows.map((e) => _DemoQ.fromMap(e as Map<String, dynamic>)).toList();

      // 1) Questions de démo choisies (is_demo = true), dans l'ordre prévu.
      List<_DemoQ> list = [];
      try {
        final demo = await Supabase.instance.client
            .from('questions').select('*')
            .eq('theme_id', themeId)
            .eq('is_demo', true)
            .eq('is_active', true)
            .order('demo_order', ascending: true)
            .limit(_maxQ) as List;
        list = parse(demo);
      } catch (e) {
        // Colonne is_demo absente (script SQL pas encore lancé) → secours.
        debugPrint('Demo: questions is_demo indisponibles ($e)');
      }

      // 2) Secours : questions aléatoires du thème.
      if (list.isEmpty) {
        final data = await Supabase.instance.client
            .from('questions').select('*')
            .eq('theme_id', themeId)
            .eq('is_active', true)
            .limit(20) as List;
        list = parse(data)..shuffle();
      }

      if (list.isEmpty) { _setError('Aucune question disponible pour ce thème.'); return; }

      if (mounted) {
        setState(() {
          _questions = list.take(_maxQ).toList();
          _loading = false;
        });
        await _slideCtrl.forward().orCancel;
        if (mounted) _flow.startQuestionFlow(_spoken(_questions[_idx]));
      }
    } catch (e) {
      _setError('Erreur de chargement.');
      debugPrint('Demo load: $e');
    }
  }

  void _setError(String msg) {
    if (mounted) setState(() { _loadError = msg; _loading = false; });
  }

  void _revealNow() {
    HapticFeedback.mediumImpact();
    _flow.revealNow();
  }

  void _skipToAnswering() {
    HapticFeedback.selectionClick();
    _flow.skipToAnswering();
  }

  void _nextQuestion() {
    HapticFeedback.lightImpact();
    if (_idx >= _questions.length - 1) {
      _flow.stop();
      setState(() => _ended = true);
      return;
    }
    _slideCtrl.reset();
    setState(() => _idx++);
    _slideCtrl.forward();
    _flow.startQuestionFlow(_spoken(_questions[_idx]));
  }

  // ─────────────────────────────────────────────
  //  BUILD
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (_ended) {
      return _EndDemoScreen(onUnlock: widget.onUnlock, onBack: () => Navigator.pop(context));
    }

    if (_loadError != null) {
      return GameFullScreen(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('😢', style: TextStyle(fontSize: 56)),
              const SizedBox(height: 16),
              Text(_loadError!,
                  style: const TextStyle(color: _white, fontSize: 16), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              StickerButton(
                label: 'Retour',
                icon: Icons.arrow_back_rounded,
                color: Colors.white,
                onTap: () => Navigator.pop(context),
              ),
            ]),
          ),
        ),
      );
    }

    if (_loading || _questions.isEmpty) {
      return const GameFullScreen(
        child: Center(
          child: SizedBox(width: 38, height: 38,
              child: CircularProgressIndicator(strokeWidth: 3, color: _yellow)),
        ),
      );
    }

    final q = _questions[_idx];
    final state = _flow.state;
    final progress = (_idx + 1) / _questions.length;
    final canReveal = state == GameFlowState.answering || state == GameFlowState.timeUp;
    final isLast = _idx >= _questions.length - 1;

    return Scaffold(
      body: TouchlyBackground(
        child: SafeArea(
          child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.wide,
                child: Column(
            children: [
              _DemoTopBar(
                current: _idx + 1,
                total: _questions.length,
                progress: progress,
                themeLabel: _themeLabel,
                onExit: _showExitDialog,
              ),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _DemoBadge(state: state, readingIndex: _flow.readingIndex),
              ),
              Expanded(
                child: SlideTransition(
                  position: _slideAnim,
                  child: GameStageLayout(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                          card: PhysicalQuestionCard(
                          key: ValueKey('card-${q.id}'),
                          number: _idx + 1,
                          question: q.questionText,
                          answers: [q.answerA, q.answerB, q.answerC],
                          correctLetter: q.correctAnswer,
                          showAnswers: true,
                          revealed: state == GameFlowState.revealing,
                          readingIndex: _flow.readingIndex,
                          overlay: state == GameFlowState.countdown ? const GoBurst() : null,
                        ),
                          controls: [

                        if (state == GameFlowState.readingQuestion)
                          ReadingAloudBar(
                            label: (_flow.readingIndex ?? -1) < 0
                                ? 'La voix lit la question…'
                                : 'La voix lit les réponses…',
                            onSkip: _skipToAnswering,
                          ),
                        if (state == GameFlowState.answering)
                          FuseTimerBar(secondsLeft: _flow.secondsLeft, progress: _flow.answerProgress),
                        if (state == GameFlowState.timeUp) const TimeUpSticker(),

                        if (state == GameFlowState.revealing &&
                            q.anecdote != null &&
                            q.anecdote!.trim().isNotEmpty)
                          AnecdoteSticker(
                            key: ValueKey('anecdote-${q.id}'),
                            anecdote: q.anecdote!,
                            source: q.anecdoteSource,
                            sourceUrl: q.anecdoteSourceUrl,
                          ),

                        if (state == GameFlowState.revealing) ...[
                          const SizedBox(height: 6),
                          StickerButton(
                            label: isLast ? 'Débloquer le jeu complet' : 'Question suivante',
                            icon: isLast ? Icons.lock_open_rounded : Icons.arrow_forward_rounded,
                            color: isLast ? _yellow : _correct,
                            textColor: isLast ? TouchlyColors.ink : _white,
                            onTap: _nextQuestion,
                          ),
                        ] else if (canReveal) ...[
                          const SizedBox(height: 18),
                          StickerButton(
                            label: 'Révéler la réponse',
                            icon: Icons.visibility_rounded,
                            onTap: _revealNow,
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
      ),
    );
  }

  void _showExitDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quitter la démo ?'),
        content: const Text('Tu pourras rejouer quand tu veux !'),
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

// ═════════════════════════════════════════════════════════════════════════
//  Écran fin de démo
// ═════════════════════════════════════════════════════════════════════════

// Petit modèle interne pour lister les fonctionnalités du jeu complet.
class _Feature {
  final String emoji, title, sub;
  final Color accent;
  const _Feature(this.emoji, this.title, this.sub, this.accent);
}

class _EndDemoScreen extends StatefulWidget {
  final VoidCallback onUnlock;
  final VoidCallback onBack;
  const _EndDemoScreen({required this.onUnlock, required this.onBack});

  @override
  State<_EndDemoScreen> createState() => _EndDemoScreenState();
}

class _EndDemoScreenState extends State<_EndDemoScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro; // entrée (scale + fade)
  late final Animation<double> _scaleAnim, _fadeAnim;
  late final AnimationController _pulse;  // halo pulsé derrière le trophée

  // ── Les fonctionnalités mises en avant ──────────────────────────────
  static const _features = <_Feature>[
    _Feature('🎯', 'Des centaines de questions',
        'Football, Pokémon, Cinéma, Science…', _answerA),
    _Feature('🎙️', 'Voix off automatique',
        "Le maître du jeu n'a rien à lire", _answerB),
    _Feature('🎵', 'Blind tests & modes de jeu',
        'Musical, rapidité, détente…', _answerC),
    _Feature('🛍️', 'Nouveaux thèmes',
        'Mis à jour régulièrement dans la boutique', _correct),
  ];

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _scaleAnim = Tween<double>(begin: 0.7, end: 1.0)
        .animate(CurvedAnimation(parent: _intro, curve: Curves.easeOutBack));
    _fadeAnim = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _intro, curve: Curves.easeOut));
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
    _intro.forward();
  }

  @override
  void dispose() {
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TouchlyBackground(
        child: SafeArea(
          child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.reading,
                child: Column(
            children: [
              // ── Contenu défilable (au cas où petit écran) ───────────
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: FadeTransition(
                    opacity: _fadeAnim,
                    child: Column(
                      children: [
                        // ── HERO trophée ─────────────────────────────
                        ScaleTransition(
                          scale: _scaleAnim,
                          child: SizedBox(
                            height: 190,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Halos pulsés
                                AnimatedBuilder(
                                  animation: _pulse,
                                  builder: (_, __) {
                                    final t = _pulse.value;
                                    return Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        _haloRing(120 + t * 70, (1 - t) * 0.25),
                                        _haloRing(120 + ((t + 0.5) % 1) * 70,
                                            (1 - ((t + 0.5) % 1)) * 0.22),
                                      ],
                                    );
                                  },
                                ),
                                // Petites étoiles décoratives
                                const Positioned(
                                    top: 8, left: 40,
                                    child: Text('✨', style: TextStyle(fontSize: 20))),
                                const Positioned(
                                    top: 24, right: 44,
                                    child: Text('⭐', style: TextStyle(fontSize: 16))),
                                const Positioned(
                                    bottom: 18, left: 60,
                                    child: Text('⭐', style: TextStyle(fontSize: 14))),
                                // Badge trophée sur explosion BD
                                const GoBurst(label: ''),
                                Container(
                                  width: 112, height: 112,
                                  decoration: touchlySticker(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    borderWidth: 3,
                                    depth: 5,
                                  ),
                                  child: const Center(
                                    child: Text('🏆',
                                        style: TextStyle(fontSize: 58)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // ── Titre + accroche ─────────────────────────
                        ScaleTransition(
                          scale: _scaleAnim,
                          child: Column(children: [
                            const StrokeText('Tu as adoré ! 🎉',
                                strokeColor: TouchlyColors.ink,
                                strokeWidth: 7,
                                style: TextStyle(
                                    fontFamily: TouchlyFonts.card,
                                    color: _yellow, fontSize: 31,
                                    fontWeight: FontWeight.w800)),
                            const SizedBox(height: 8),
                            Text(
                              'Ça, c\'était juste un aperçu.\nVoilà tout ce qui t\'attend 👇',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: _textSub.withOpacity(0.95),
                                  fontSize: 14.5, height: 1.5,
                                  fontWeight: FontWeight.w600),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 22),

                        // ── Bandeau "JEU COMPLET" ────────────────────
                        Row(children: [
                          Expanded(
                              child: Container(height: 1,
                                  color: Colors.white.withOpacity(0.1))),
                          Padding(
                            padding:
                            const EdgeInsets.symmetric(horizontal: 12),
                            child: const StickerBadge(
                              label: 'JEU COMPLET',
                              icon: Icons.lock_open_rounded,
                              fontSize: 13,
                              angle: -0.03,
                            ),
                          ),
                          Expanded(
                              child: Container(height: 1,
                                  color: Colors.white.withOpacity(0.1))),
                        ]),
                        const SizedBox(height: 16),

                        // ── Cartes fonctionnalités ───────────────────
                        ...List.generate(_features.length, (i) {
                          final f = _features[i];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 11),
                            child: _PerkCard(
                                feature: f, delayMs: 120 + i * 90),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),

              // ── CTA fixés en bas ────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 22),
                child: Column(children: [
                  StickerButton(
                    label: 'Créer mon compte gratuit',
                    icon: Icons.person_add_alt_1_rounded,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RegisterPage()),
                    ),
                  ),
                  const SizedBox(height: 12),
                  StickerButton(
                    label: 'Rejouer la démo',
                    icon: Icons.replay_rounded,
                    color: Colors.white,
                    onTap: widget.onBack,
                  ),
                ]),
              ),
            ],
          ),
              ),
        ),
      ),
    );
  }

  // Anneau de halo (cercle bordé translucide).
  Widget _haloRing(double size, double opacity) => Container(
    width: size, height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
          color: _yellow.withOpacity(opacity.clamp(0, 1)), width: 1.5),
    ),
  );
}

// ── Carte fonctionnalité (accent coloré + entrée animée) ────────────────
class _PerkCard extends StatefulWidget {
  final _Feature feature;
  final int delayMs;
  const _PerkCard({required this.feature, this.delayMs = 0});

  @override
  State<_PerkCard> createState() => _PerkCardState();
}

class _PerkCardState extends State<_PerkCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 480));
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.feature;
    return FadeTransition(
      opacity: _c,
      child: SlideTransition(
        position: Tween<Offset>(
            begin: const Offset(0.15, 0), end: Offset.zero)
            .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic)),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: touchlySticker(color: Colors.white, radius: 20, depth: 4),
          child: Row(children: [
            // Icône dans une pastille de la couleur des cartes
            Container(
              width: 48, height: 48,
              decoration: touchlySticker(color: f.accent, radius: 14, borderWidth: 2, depth: 2.5),
              child: Center(
                  child: Text(f.emoji, style: const TextStyle(fontSize: 24))),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.title,
                      style: const TextStyle(
                          fontFamily: TouchlyFonts.card,
                          color: TouchlyColors.ink, fontSize: 15,
                          fontWeight: FontWeight.w800, height: 1.2)),
                  const SizedBox(height: 3),
                  Text(f.sub,
                      style: TextStyle(
                          color: TouchlyColors.ink.withOpacity(0.65), fontSize: 12.5, height: 1.3)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.check_circle_rounded, color: f.accent, size: 22),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Widgets UI
// ─────────────────────────────────────────────

class _DemoTopBar extends StatelessWidget {
  final int current, total;
  final double progress;
  final String themeLabel;
  final VoidCallback onExit;
  const _DemoTopBar({required this.current, required this.total,
    required this.progress, required this.themeLabel, required this.onExit});

  @override
  Widget build(BuildContext context) => Padding(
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
            child: const Icon(Icons.close_rounded, color: _white, size: 21),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(themeLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: TouchlyFonts.card,
                fontWeight: FontWeight.w800,
                color: _white,
                fontSize: 15.5,
                shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
              )),
        ),
        const SizedBox(width: 8),
        StickerBadge(label: '$current / $total', fontSize: 15, angle: 0.03),
      ]),
      const SizedBox(height: 12),
      _StickerProgress(value: progress),
    ]),
  );
}

/// Barre de progression autocollant (jaune, contour franc).
class _StickerProgress extends StatelessWidget {
  final double value;
  const _StickerProgress({required this.value});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Container(
            height: 14,
            decoration: BoxDecoration(
              color: TouchlyColors.ink.withOpacity(0.45),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: Colors.white.withOpacity(0.6), width: 1.5),
            ),
            alignment: Alignment.centerLeft,
            child: Container(
              width: (c.maxWidth - 3) * v,
              decoration: BoxDecoration(
                color: _yellow,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ),
      );
}

class _DemoBadge extends StatelessWidget {
  final GameFlowState state;
  final int? readingIndex;
  const _DemoBadge({required this.state, this.readingIndex});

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
        return const GameStepChip(label: 'Go !', icon: Icons.bolt_rounded, color: TouchlyColors.brandYellow);
      case GameFlowState.answering:
        return const GameStepChip(
            label: 'Tapez la bonne carte !', icon: Icons.back_hand_rounded, color: TouchlyColors.brandYellow);
      case GameFlowState.timeUp:
        return const GameStepChip(label: 'Temps écoulé !', icon: Icons.alarm_rounded, color: TouchlyColors.brandRed);
      case GameFlowState.revealing:
        return const GameStepChip(
            label: 'Réponse révélée', icon: Icons.visibility_rounded, color: TouchlyColors.cardGreen);
      case GameFlowState.idle:
        return const GameStepChip(label: 'Mode démo', icon: Icons.stars_rounded, color: Colors.white);
    }
  }
}
