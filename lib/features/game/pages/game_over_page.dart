import 'dart:math';

import 'package:flutter/material.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/widgets/game_reward_bar.dart';
import 'package:touchly/features/game/controllers/game_session_controller.dart';
import 'package:touchly/features/game/pages/player_setup_page.dart';
import 'package:touchly/features/home/pages/home_page.dart';

/// Fin de partie : gagnant (s'il y en a un), points gagnés selon la
/// progression atteinte, puis "Rejouer" ou "Accueil".
class GameOverPage extends StatefulWidget {
  final AppTheme theme;
  final GameSessionController session;
  final GameReward? reward;
  final int questionsPlayed;
  final int targetQuestions;

  /// Écran ouvert par "Rejouer" (Touchly Mix). Par défaut : saisie des
  /// joueurs pour le même thème.
  final WidgetBuilder? replayBuilder;

  /// Texte du bouton "Rejouer" (ex. : "Manche suivante").
  final String? replayLabel;

  /// Bloc ajouté sous les points gagnés (ex. : manche de championnat).
  final WidgetBuilder? extraBuilder;

  const GameOverPage({
    super.key,
    required this.theme,
    required this.session,
    required this.reward,
    required this.questionsPlayed,
    required this.targetQuestions,
    this.replayBuilder,
    this.replayLabel,
    this.extraBuilder,
  });

  @override
  State<GameOverPage> createState() => _GameOverPageState();
}

class _GameOverPageState extends State<GameOverPage> with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _confetti;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..forward();
    _confetti = AnimationController(vsync: this, duration: const Duration(seconds: 3));
    if (widget.session.hasWinner) _confetti.repeat();
  }

  @override
  void dispose() {
    _entrance.dispose();
    _confetti.dispose();
    super.dispose();
  }

  void _replay() {
    final custom = widget.replayBuilder;
    if (custom != null) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: custom));
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PlayerSetupPage(
          theme: widget.theme,
          initialNames: widget.session.playerNames,
          initialAperoMode: widget.session.aperoMode,
        ),
      ),
    );
  }

  void _home() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const GameHomePage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final winner = widget.session.winner;
    final reward = widget.reward;
    final played = reward?.played ?? widget.questionsPlayed;
    final target = reward?.target ?? widget.targetQuestions;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _home();
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: TouchlyColors.backgroundGradient),
          child: Stack(children: [
            if (winner != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _confetti,
                    builder: (context, _) => CustomPaint(painter: _ConfettiPainter(_confetti.value)),
                  ),
                ),
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: Column(children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: FadeTransition(
                          opacity: _entrance,
                          child: ScaleTransition(
                            scale: CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack),
                            child: Column(children: [
                              _Trophy(emoji: winner != null ? '👑' : '🏁'),
                              const SizedBox(height: 20),
                              Text(winner != null ? 'VICTOIRE !' : 'PARTIE TERMINÉE',
                                  style: const TextStyle(
                                      color: TouchlyColors.yellow, fontSize: 32,
                                      fontWeight: FontWeight.w900, letterSpacing: 1)),
                              const SizedBox(height: 8),
                              if (winner != null) ...[
                                Text(winner.name,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: TouchlyColors.white, fontSize: 26,
                                        fontWeight: FontWeight.w900)),
                                const SizedBox(height: 6),
                                Text(
                                  winner.isWinner
                                      ? 'remporte la partie avec ${winner.points} bonnes réponses !'
                                      : 'remporte la partie : dernier joueur en jeu !',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 14),
                                ),
                              ] else
                                Text(
                                  widget.session.everyoneEliminated
                                      ? 'Tout le monde a sauté sur les bombes 💣'
                                      : '${widget.theme.emoji}  ${widget.theme.name}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 15),
                                ),
                              const SizedBox(height: 28),
                              _RewardCard(reward: reward, played: played, target: target),
                              if (widget.extraBuilder != null) ...[
                                const SizedBox(height: 14),
                                widget.extraBuilder!(context),
                              ],
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                  YellowButton(label: widget.replayLabel ?? 'Rejouer', icon: Icons.replay_rounded, onTap: _replay),
                  const SizedBox(height: 12),
                  Pressable(
                    onTap: _home,
                    child: Container(
                      width: double.infinity,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.12)),
                      ),
                      child: const Center(
                        child: Text('🏠  Retour à l\'accueil',
                            style: TextStyle(
                                color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Trophy extends StatelessWidget {
  final String emoji;
  const _Trophy({required this.emoji});

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.center, children: [
      Container(
        width: 160, height: 160,
        decoration: BoxDecoration(shape: BoxShape.circle, color: TouchlyColors.yellow.withOpacity(0.08)),
      ),
      Container(
        width: 116, height: 116,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: TouchlyColors.yellow.withOpacity(0.16),
          border: Border.all(color: TouchlyColors.yellow.withOpacity(0.4), width: 2),
        ),
      ),
      Text(emoji, style: const TextStyle(fontSize: 60)),
    ]);
  }
}

/// Points gagnés + barre des paliers atteints.
class _RewardCard extends StatelessWidget {
  final GameReward? reward;
  final int played;
  final int target;
  const _RewardCard({required this.reward, required this.played, required this.target});

  @override
  Widget build(BuildContext context) {
    final points = reward?.points ?? EconomyRules.pointsFor(played, target);
    return GlassCard(
      borderColor: TouchlyColors.yellow.withOpacity(0.3),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.bolt_rounded, color: TouchlyColors.yellow, size: 26),
          const SizedBox(width: 6),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: points),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => Text('+$v pts',
                style: const TextStyle(
                    color: TouchlyColors.yellow, fontSize: 28, fontWeight: FontWeight.w900)),
          ),
          const Spacer(),
          Text('$played / $target questions',
              style: const TextStyle(
                  color: TouchlyColors.textSub, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 14),
        GameRewardBar(played: played, target: target, showCaption: false),
        const SizedBox(height: 12),
        Text(
          reward == null
              ? 'Points non crédités : connexion au serveur impossible pendant la partie.'
              : 'Solde : ${reward!.balance} pts · Une partie complète (100 %) rapporte '
                  '${EconomyRules.pointsFullGame} pts',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: reward == null ? TouchlyColors.warn : TouchlyColors.textSub,
              fontSize: 12, height: 1.4, fontWeight: FontWeight.w600),
        ),
      ]),
    );
  }
}

/// Pluie de confettis dessinée en CustomPainter — légère et fluide.
class _ConfettiPainter extends CustomPainter {
  final double t;
  _ConfettiPainter(this.t);

  static final _rand = Random(42);
  static final List<_ConfettiParticle> _particles = List.generate(
    40,
    (i) => _ConfettiParticle(
      x: _rand.nextDouble(),
      speed: 0.3 + _rand.nextDouble() * 0.7,
      size: 4 + _rand.nextDouble() * 5,
      color: const [
        TouchlyColors.yellow,
        TouchlyColors.correct,
        TouchlyColors.answerB,
        TouchlyColors.answerC,
        TouchlyColors.answerA,
      ][_rand.nextInt(5)],
      phase: _rand.nextDouble(),
    ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in _particles) {
      final progress = (t * p.speed + p.phase) % 1.0;
      final dx = p.x * size.width + sin(progress * pi * 4) * 14;
      final dy = progress * size.height;
      paint.color = p.color.withOpacity(1 - progress * 0.4);
      canvas.drawCircle(Offset(dx, dy), p.size / 2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => oldDelegate.t != t;
}

class _ConfettiParticle {
  final double x, speed, size, phase;
  final Color color;
  _ConfettiParticle({
    required this.x,
    required this.speed,
    required this.size,
    required this.color,
    required this.phase,
  });
}
