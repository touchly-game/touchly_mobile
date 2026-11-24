import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

Color _accentOf(AppTheme t) => t.accentColor ?? TouchlyColors.accentFor(t.name);
Color _playerColor(int i) => TouchlyColors.avatarPalette[i % TouchlyColors.avatarPalette.length];

// ─────────────────────────────────────────────
//  Carte d'accès sur l'écran d'accueil
// ─────────────────────────────────────────────

/// "Touchly Mix — Chacun son thème, une seule partie !"
class TouchlyMixCard extends StatelessWidget {
  /// Thèmes débloqués : leurs emojis composent l'illustration du mélange.
  final List<AppTheme> themes;
  final VoidCallback onTap;

  const TouchlyMixCard({super.key, required this.themes, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              TouchlyColors.violet.withOpacity(0.45),
              TouchlyColors.bgLight.withOpacity(0.25),
            ],
          ),
          border: Border.all(color: TouchlyColors.yellow.withOpacity(0.35)),
          boxShadow: [
            BoxShadow(color: TouchlyColors.violet.withOpacity(0.25), blurRadius: 24, offset: const Offset(0, 10)),
          ],
        ),
        child: Row(children: [
          _MixEmblem(emojis: [for (final t in themes.take(4)) t.emoji]),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Flexible(
                  child: Text('Touchly Mix',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: TouchlyColors.yellow,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text('NOUVEAU',
                      style: TextStyle(
                          color: TouchlyColors.navy, fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: 0.6)),
                ),
              ]),
              const SizedBox(height: 3),
              const Text('Chacun son thème, une seule partie !',
                  style: TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: TouchlyColors.primaryButtonGradient,
              boxShadow: [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.4), blurRadius: 12)],
            ),
            child: const Icon(Icons.shuffle_rounded, color: TouchlyColors.navy, size: 22),
          ),
        ]),
      ),
    );
  }
}

/// Petites bulles de thèmes qui se chevauchent autour d'un symbole "mix".
class _MixEmblem extends StatelessWidget {
  final List<String> emojis;
  const _MixEmblem({required this.emojis});

  @override
  Widget build(BuildContext context) {
    final list = emojis.isEmpty ? const ['🌍', '⚽', '🎬', '⚡'] : emojis;
    const positions = [Offset(0, 0), Offset(26, 0), Offset(0, 26), Offset(26, 26)];
    return SizedBox(
      width: 60,
      height: 60,
      child: Stack(clipBehavior: Clip.none, children: [
        for (var i = 0; i < math.min(list.length, 4); i++)
          Positioned(
            left: positions[i].dx,
            top: positions[i].dy,
            child: Transform.rotate(
              angle: (i.isEven ? -1 : 1) * 0.12,
              child: Container(
                width: 34, height: 34,
                decoration: BoxDecoration(
                  color: TouchlyColors.handColors[i % 4].withOpacity(0.9),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Colors.white.withOpacity(0.8), width: 1.5),
                ),
                child: Center(child: Text(list[i], style: const TextStyle(fontSize: 16))),
              ),
            ),
          ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  Briques de l'écran Touchly Mix
// ─────────────────────────────────────────────

class MixHeader extends StatelessWidget {
  final String stepLabel;
  final VoidCallback onBack;
  const MixHeader({super.key, required this.stepLabel, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(children: [
        TouchlyBackButton(onTap: onBack),
        const SizedBox(width: 12),
        const Text('🔀', style: TextStyle(fontSize: 18)),
        const SizedBox(width: 6),
        const Expanded(
          child: Text('Touchly Mix',
              style: TextStyle(color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: TouchlyColors.yellow.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: TouchlyColors.yellow.withOpacity(0.3)),
          ),
          child: Text(stepLabel,
              style: const TextStyle(color: TouchlyColors.yellow, fontSize: 12.5, fontWeight: FontWeight.w900)),
        ),
      ]),
    );
  }
}

/// Pastilles des joueurs : choix déjà faits (emoji) et joueur en cours.
class MixPlayersProgress extends StatelessWidget {
  final List<String> names;
  final List<String?> pickedEmojis;
  final int current;

  const MixPlayersProgress({
    super.key,
    required this.names,
    required this.pickedEmojis,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: names.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final isCurrent = i == current;
          final emoji = pickedEmojis[i];
          final color = _playerColor(i);
          return Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 38, height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: emoji != null ? color.withOpacity(0.25) : Colors.white.withOpacity(0.06),
                border: Border.all(
                  color: isCurrent ? TouchlyColors.yellow : color.withOpacity(emoji != null ? 0.7 : 0.25),
                  width: isCurrent ? 2.5 : 1.5,
                ),
                boxShadow: isCurrent
                    ? [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.4), blurRadius: 10)]
                    : null,
              ),
              child: Center(
                child: emoji != null && !isCurrent
                    ? Text(emoji, style: const TextStyle(fontSize: 17))
                    : Text(names[i].isNotEmpty ? names[i][0].toUpperCase() : '?',
                        style: TextStyle(
                            color: isCurrent ? TouchlyColors.yellow : color,
                            fontSize: 15, fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: 52,
              child: Text(names[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: isCurrent ? TouchlyColors.white : TouchlyColors.textSub,
                      fontSize: 10, fontWeight: FontWeight.w700)),
            ),
          ]);
        },
      ),
    );
  }
}

/// Carte de thème sélectionnable.
class MixThemeCard extends StatelessWidget {
  final AppTheme theme;
  final int availableQuestions;
  final bool selected;
  final List<String> chosenBy;
  final VoidCallback onTap;

  const MixThemeCard({
    super.key,
    required this.theme,
    required this.availableQuestions,
    required this.selected,
    required this.chosenBy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(theme);
    final empty = availableQuestions == 0;
    return Pressable(
      onTap: onTap,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        scale: selected ? 1.03 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: selected
                  ? [accent.withOpacity(0.45), TouchlyColors.yellow.withOpacity(0.12)]
                  : [accent.withOpacity(0.16), Colors.white.withOpacity(0.04)],
            ),
            border: Border.all(
              color: selected ? TouchlyColors.yellow : Colors.white.withOpacity(0.10),
              width: selected ? 2.2 : 1,
            ),
            boxShadow: selected
                ? [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.35), blurRadius: 18, offset: const Offset(0, 6))]
                : null,
          ),
          child: Opacity(
            opacity: empty ? 0.45 : 1,
            child: Stack(fit: StackFit.expand, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ThemeThumb(theme: theme, size: 50, radius: 16),
                const Spacer(),
                Text(theme.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w900, height: 1.15)),
                const SizedBox(height: 4),
                Text(empty ? 'Aucune question' : '$availableQuestions questions',
                    style: TextStyle(
                        color: TouchlyColors.textSub.withOpacity(0.9), fontSize: 11, fontWeight: FontWeight.w700)),
              ]),
              // Coche de sélection
              Positioned(
                top: 0, right: 0,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  scale: selected ? 1 : 0,
                  child: Container(
                    width: 26, height: 26,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: TouchlyColors.yellow),
                    child: const Icon(Icons.check_rounded, size: 17, color: TouchlyColors.navy),
                  ),
                ),
              ),
              // Déjà choisi par d'autres joueurs (autorisé)
              if (chosenBy.isNotEmpty && !selected)
                Positioned(
                  top: 0, right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('👥 ${chosenBy.length}',
                        style: const TextStyle(color: TouchlyColors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Thèmes verrouillés : visibles mais non sélectionnables.
class MixLockedThemes extends StatelessWidget {
  final List<AppTheme> themes;
  final VoidCallback onTap;
  const MixLockedThemes({super.key, required this.themes, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.lock_rounded, size: 14, color: TouchlyColors.textSub.withOpacity(0.7)),
        const SizedBox(width: 6),
        Text('À débloquer dans la boutique',
            style: TextStyle(
                color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 12, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in themes)
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Opacity(
                opacity: 0.55,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(t.emoji, style: const TextStyle(fontSize: 13)),
                  const SizedBox(width: 6),
                  Text(t.name,
                      style: const TextStyle(color: TouchlyColors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
      ]),
    ]);
  }
}

/// Transition "Passe le téléphone à …".
class MixHandoffView extends StatefulWidget {
  final String previousName;
  final AppTheme previousTheme;
  final String nextName;
  final int nextIndex;
  final int total;
  final VoidCallback onReady;
  final VoidCallback onBack;

  const MixHandoffView({
    super.key,
    required this.previousName,
    required this.previousTheme,
    required this.nextName,
    required this.nextIndex,
    required this.total,
    required this.onReady,
    required this.onBack,
  });

  @override
  State<MixHandoffView> createState() => _MixHandoffViewState();
}

class _MixHandoffViewState extends State<MixHandoffView> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = _playerColor(widget.nextIndex);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: Column(children: [
        Align(alignment: Alignment.centerLeft, child: TouchlyBackButton(onTap: widget.onBack)),
        const Spacer(),
        // Le téléphone qui glisse d'un joueur à l'autre
        SizedBox(
          height: 120,
          width: 240,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final t = Curves.easeInOutCubic.transform(_ctrl.value < 0.7 ? _ctrl.value / 0.7 : 1);
              return Stack(alignment: Alignment.center, children: [
                Positioned(left: 0, child: _Hand(color: _playerColor(widget.nextIndex - 1))),
                Positioned(right: 0, child: _Hand(color: color, flip: true)),
                Transform.translate(
                  offset: Offset(-70 + 140 * t, -10 * math.sin(t * math.pi)),
                  child: Transform.rotate(
                    angle: -0.2 + 0.4 * t,
                    child: Container(
                      width: 46, height: 76,
                      decoration: BoxDecoration(
                        color: TouchlyColors.navy,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: TouchlyColors.yellow, width: 3),
                        boxShadow: [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.4), blurRadius: 16)],
                      ),
                      child: const Center(child: Text('🔀', style: TextStyle(fontSize: 18))),
                    ),
                  ),
                ),
              ]);
            },
          ),
        ),
        const SizedBox(height: 26),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '${widget.previousName} a choisi ${widget.previousTheme.emoji} ${widget.previousTheme.name}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 18),
        const Text('Passe le téléphone à',
            style: TextStyle(color: TouchlyColors.textSub, fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text('${widget.nextName} !',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: TouchlyColors.yellow, fontSize: 36, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text('Joueur ${widget.nextIndex + 1} sur ${widget.total}',
            style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 13, fontWeight: FontWeight.w700)),
        const Spacer(),
        YellowButton(
          label: 'C\'est moi, j\'y vais !',
          icon: Icons.touch_app_rounded,
          onTap: widget.onReady,
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: widget.onBack,
          child: Text('← ${widget.previousName} veut modifier son choix',
              style: const TextStyle(color: TouchlyColors.textSub, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _Hand extends StatelessWidget {
  final Color color;
  final bool flip;
  const _Hand({required this.color, this.flip = false});

  @override
  Widget build(BuildContext context) => Transform.flip(
        flipX: flip,
        child: Icon(Icons.back_hand_rounded, size: 54, color: color.withOpacity(0.9)),
      );
}

/// Barre de répartition des thèmes (part de joueurs par thème).
class MixDistributionBar extends StatelessWidget {
  final List<AppTheme> themes; // un par joueur
  const MixDistributionBar({super.key, required this.themes});

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    final byId = <String, AppTheme>{};
    for (final t in themes) {
      counts[t.id] = (counts[t.id] ?? 0) + 1;
      byId[t.id] = t;
    }
    final entries = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final total = themes.length;

    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('RÉPARTITION DES QUESTIONS',
            style: TextStyle(color: TouchlyColors.textSub, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 14,
            child: Row(children: [
              for (final e in entries)
                Expanded(
                  flex: e.value,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: v,
                        child: Container(
                          margin: const EdgeInsets.only(right: 2),
                          color: _accentOf(byId[e.key]!),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final e in entries)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 9, height: 9,
                decoration: BoxDecoration(color: _accentOf(byId[e.key]!), shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text('${byId[e.key]!.emoji} ${byId[e.key]!.name} · ${(e.value * 100 / total).round()} %',
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ]),
        ]),
      ]),
    );
  }
}

/// Ligne du récapitulatif : joueur → thème (modifiable).
class MixRecapRow extends StatelessWidget {
  final int index;
  final String name;
  final AppTheme theme;
  final VoidCallback onEdit;

  const MixRecapRow({
    super.key,
    required this.index,
    required this.name,
    required this.theme,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final color = _playerColor(index);
    final accent = _accentOf(theme);
    return Pressable(
      onTap: onEdit,
      pressedScale: 0.98,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white.withOpacity(0.06),
          border: Border.all(color: Colors.white.withOpacity(0.10)),
        ),
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.22),
              border: Border.all(color: color.withOpacity(0.6), width: 1.5),
            ),
            child: Center(
              child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withOpacity(0.5)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(theme.emoji, style: const TextStyle(fontSize: 13)),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(theme.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: TouchlyColors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.edit_rounded, size: 16, color: TouchlyColors.textSub.withOpacity(0.7)),
        ]),
      ),
    );
  }
}

/// Gros bouton "MIX IT !" qui pulse légèrement.
class MixItButton extends StatefulWidget {
  final VoidCallback onTap;
  const MixItButton({super.key, required this.onTap});

  @override
  State<MixItButton> createState() => _MixItButtonState();
}

class _MixItButtonState extends State<MixItButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 1.03).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
      child: Pressable(
        onTap: widget.onTap,
        child: Container(
          height: 64,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [TouchlyColors.yellow, TouchlyColors.yellowDeep, TouchlyColors.orange],
            ),
            boxShadow: [
              BoxShadow(color: TouchlyColors.yellow.withOpacity(0.5), blurRadius: 28, offset: const Offset(0, 10)),
            ],
          ),
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.shuffle_rounded, color: TouchlyColors.navy, size: 26),
            SizedBox(width: 10),
            Text('MIX IT !',
                style: TextStyle(
                    color: TouchlyColors.navy, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
          ]),
        ),
      ),
    );
  }
}

/// Animation du mélange : les thèmes tourbillonnent puis se rejoignent.
class MixingView extends StatefulWidget {
  final List<AppTheme> themes;
  const MixingView({super.key, required this.themes});

  @override
  State<MixingView> createState() => _MixingViewState();
}

class _MixingViewState extends State<MixingView> with SingleTickerProviderStateMixin {
  late final AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..repeat();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themes = widget.themes;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 220,
          height: 220,
          child: AnimatedBuilder(
            animation: _spin,
            builder: (context, _) {
              final t = _spin.value;
              // Le rayon se resserre puis s'ouvre : effet "shaker"
              final radius = 60 + 26 * math.cos(t * 2 * math.pi);
              return Stack(alignment: Alignment.center, children: [
                Container(
                  width: 86, height: 86,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: TouchlyColors.primaryButtonGradient,
                    boxShadow: [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.5), blurRadius: 30)],
                  ),
                  child: Transform.rotate(
                    angle: t * 2 * math.pi,
                    child: const Icon(Icons.shuffle_rounded, color: TouchlyColors.navy, size: 40),
                  ),
                ),
                for (var i = 0; i < themes.length; i++)
                  Transform.translate(
                    offset: Offset(
                      radius * math.cos(t * 2 * math.pi + i * 2 * math.pi / themes.length),
                      radius * math.sin(t * 2 * math.pi + i * 2 * math.pi / themes.length),
                    ),
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _accentOf(themes[i]).withOpacity(0.85),
                        border: Border.all(color: Colors.white.withOpacity(0.8), width: 2),
                      ),
                      child: Center(child: Text(themes[i].emoji, style: const TextStyle(fontSize: 20))),
                    ),
                  ),
              ]);
            },
          ),
        ),
        const SizedBox(height: 26),
        const Text('Touchly mélange les questions…',
            style: TextStyle(color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text('${themes.length} thème${themes.length > 1 ? 's' : ''} dans le shaker 🍹',
            style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// Message plein écran (erreur / aucun thème).
class MixMessage extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  const MixMessage({
    super.key,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        const Align(alignment: Alignment.centerLeft, child: TouchlyBackButton()),
        const Spacer(),
        Text(emoji, style: const TextStyle(fontSize: 56)),
        const SizedBox(height: 14),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: TouchlyColors.white, fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: TouchlyColors.textSub, fontSize: 14, height: 1.4)),
        const Spacer(),
        YellowButton(label: actionLabel, icon: Icons.arrow_forward_rounded, onTap: onAction),
      ]),
    );
  }
}
