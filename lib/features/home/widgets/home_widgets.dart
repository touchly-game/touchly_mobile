import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:touchly/core/models/app_theme.dart';

import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/adult_content_gate.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';
import 'package:touchly/features/home/widgets/sticky_hands.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

// ─────────────────────────────────────────────
//  Briques réutilisables
// ─────────────────────────────────────────────

// ─────────────────────────────────────────────
//  En-tête
// ─────────────────────────────────────────────
/// Barre du haut, toujours visible : logo, solde de points, boutique, compte.
class HomeTopBar extends StatelessWidget {
  final int balance;
  final int newThemes;
  final String initials;
  final String displayName;
  final VoidCallback onPoints;
  final VoidCallback onStore;
  final VoidCallback onAvatarTap;

  const HomeTopBar({
    super.key,
    required this.balance,
    required this.newThemes,
    required this.initials,
    required this.displayName,
    required this.onPoints,
    required this.onStore,
    required this.onAvatarTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: Image.asset('lib/assets/images/logo_touchly.png', height: 44, fit: BoxFit.contain),
        ),
      ),
      const SizedBox(width: 8),
      PointsPill(balance: balance, onTap: onPoints),
      const SizedBox(width: 8),
      StoreHeaderButton(newCount: newThemes, onTap: onStore),
      const SizedBox(width: 8),
      Semantics(
        button: true,
        label: 'Compte ${displayName.isNotEmpty ? displayName : 'Joueur'}',
        child: Pressable(
          onTap: onAvatarTap,
          child: Container(
            width: 42,
            height: 42,
            decoration: touchlySticker(color: Colors.white, shape: BoxShape.circle, borderWidth: 2.5, depth: 3),
            child: Center(
              child: initials.isNotEmpty && initials != '?'
                  ? Text(initials,
                      style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 16))
                  : const Icon(Icons.person_rounded, color: TouchlyColors.ink, size: 22),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Solde de points (jaune, toujours visible). Le chiffre défile quand il change.
class PointsPill extends StatelessWidget {
  final int balance;
  final VoidCallback onTap;
  const PointsPill({super.key, required this.balance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Mes points Touchly : $balance',
      child: Pressable(
        onTap: onTap,
        child: Container(
          height: 42,
          padding: const EdgeInsets.fromLTRB(8, 0, 6, 0),
          decoration: touchlySticker(color: TouchlyColors.yellow, radius: 21, depth: 3),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.bolt_rounded, color: TouchlyColors.ink, size: 21),
            TweenAnimationBuilder<int>(
              tween: IntTween(end: balance),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text('$v',
                  style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 18)),
            ),
            const SizedBox(width: 6),
            Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: TouchlyColors.ink),
              child: const Icon(Icons.add_rounded, size: 16, color: TouchlyColors.yellow),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Accès boutique dans la barre du haut, avec une pastille quand de
/// nouveaux thèmes sont sortis.
class StoreHeaderButton extends StatefulWidget {
  final int newCount;
  final VoidCallback onTap;
  const StoreHeaderButton({super.key, required this.newCount, required this.onTap});

  @override
  State<StoreHeaderButton> createState() => _StoreHeaderButtonState();
}

class _StoreHeaderButtonState extends State<StoreHeaderButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(StoreHeaderButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.newCount > 0 && !_pulse.isAnimating) _pulse.repeat(reverse: true);
    if (widget.newCount == 0 && _pulse.isAnimating) _pulse.stop();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.newCount;
    return Semantics(
      button: true,
      label: n > 0 ? 'Boutique, $n nouveau${n > 1 ? 'x' : ''} thème${n > 1 ? 's' : ''}' : 'Boutique',
      child: Pressable(
        onTap: widget.onTap,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 2,
              top: 2,
              child: Container(
                width: 42,
                height: 42,
                decoration: touchlySticker(color: TouchlyColors.cardRed, shape: BoxShape.circle, borderWidth: 2.5, depth: 3),
                child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 22),
              ),
            ),
            if (n > 0)
              Positioned(
                right: -4,
                top: -4,
                child: ScaleTransition(
                  scale: Tween(begin: 0.9, end: 1.12).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 22),
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: touchlySticker(color: TouchlyColors.yellow, radius: 11, borderWidth: 2, depth: 1.5),
                    child: Center(
                      child: Text(n > 9 ? '9+' : '$n',
                          style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 12.5)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Salutation sous la barre du haut.
class HomeGreeting extends StatelessWidget {
  final String firstName;
  const HomeGreeting({super.key, required this.firstName});

  String get _greeting {
    final h = DateTime.now().hour;
    if (h >= 18 || h < 5) return 'Bonsoir';
    return 'Salut';
  }

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Flexible(
        child: Text(
          firstName.isNotEmpty ? '$_greeting $firstName 👋' : '$_greeting 👋',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: TouchlyFonts.card,
            color: TouchlyColors.white,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
          ),
        ),
      ),
      const SizedBox(width: 10),
      // Signature Touchly : les 4 couleurs des mains
      for (final c in TouchlyColors.handColors)
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(right: 4),
          decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: TouchlyColors.ink, width: 1)),
        ),
    ]);
  }
}

// ─────────────────────────────────────────────
//  HERO — action principale (reprendre / jouer / découvrir)
// ─────────────────────────────────────────────
class ResumeHeroCard extends StatelessWidget {
  final AppTheme theme;
  final int played; // questions déjà jouées
  final int? total; // questions du thème (si connu)
  final VoidCallback onResume;

  const ResumeHeroCard({
    super.key,
    required this.theme,
    required this.played,
    required this.total,
    required this.onResume,
  });

  @override
  Widget build(BuildContext context) {
    final next = played + 1;
    final t = (total != null && total! > 0) ? math.max(total!, played) : null;
    final progress = t != null ? played / t : 0.0;

    return _HeroShell(
      badgeIcon: Icons.bolt_rounded,
      badgeLabel: 'PARTIE EN COURS',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          RingProgress(
            value: progress,
            size: 76,
            stroke: 4.5,
            child: ThemeThumb(theme: theme, size: 58, radius: 29),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(theme.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: TouchlyFonts.card,
                    color: TouchlyColors.white, fontSize: 21, fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))],
                  )),
              const SizedBox(height: 4),
              Text(
                t != null ? 'Question $next sur $t' : 'Prochaine étape : question $next',
                style: const TextStyle(
                  fontFamily: TouchlyFonts.card, color: TouchlyColors.yellow, fontSize: 14, fontWeight: FontWeight.w800,
                  shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 1.5))],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                _Chip(icon: Icons.check_rounded, label: '$played faites en démo'),
                if (t != null) _Chip(icon: Icons.flag_rounded, label: '${t - played} restantes'),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        YellowButton(
          label: 'Reprendre à la question $next',
          icon: Icons.play_arrow_rounded,
          onTap: onResume,
        ),
      ]),
    );
  }
}

class PlayLastThemeHeroCard extends StatelessWidget {
  final AppTheme theme;
  final VoidCallback onPlay;
  const PlayLastThemeHeroCard({super.key, required this.theme, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    return _HeroShell(
      badgeIcon: Icons.auto_awesome_rounded,
      badgeLabel: 'DERNIER THÈME DÉBLOQUÉ',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ThemeThumb(theme: theme, size: 64, radius: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(theme.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: TouchlyFonts.card,
                    color: TouchlyColors.white, fontSize: 21, fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))],
                  )),
              if (theme.description != null) ...[
                const SizedBox(height: 4),
                Text(theme.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.35)),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        YellowButton(label: 'Lancer une partie', icon: Icons.play_arrow_rounded, onTap: onPlay),
      ]),
    );
  }
}

class EmptyHeroCard extends StatelessWidget {
  final VoidCallback onStore;
  const EmptyHeroCard({super.key, required this.onStore});

  @override
  Widget build(BuildContext context) {
    return _HeroShell(
      badgeIcon: Icons.celebration_rounded,
      badgeLabel: 'BIENVENUE',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const StrokeText('Prêt à jouer ?',
            textAlign: TextAlign.left,
            strokeColor: TouchlyColors.ink,
            strokeWidth: 6,
            style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.yellow, fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('Débloque ton premier thème et lance la soirée.',
            style: TextStyle(color: Colors.white, fontSize: 14, height: 1.35, fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        YellowButton(label: 'Explorer les thèmes', icon: Icons.explore_rounded, onTap: onStore),
      ]),
    );
  }
}

class _HeroShell extends StatelessWidget {
  final IconData badgeIcon;
  final String badgeLabel;
  final Widget child;
  const _HeroShell({required this.badgeIcon, required this.badgeLabel, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 6)),
          BoxShadow(color: Color(0x40000000), blurRadius: 26, offset: Offset(0, 14)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(children: [
          const Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: RaysPainter(
                  base: TouchlyColors.cardBlue,
                  light: Color(0xFF5B95D6),
                  dark: Color(0xFF2F69AA),
                  center: Offset(0.85, 0.15),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              StickerBadge(label: badgeLabel, icon: badgeIcon, fontSize: 11.5, angle: -0.03),
              const SizedBox(height: 14),
              child,
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Chip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: touchlySticker(color: Colors.white, radius: 10, borderWidth: 1.8, depth: 2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: TouchlyColors.ink),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: TouchlyColors.ink, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  Tuiles de statistiques
// ─────────────────────────────────────────────

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _StatTile({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: touchlySticker(color: Colors.white, radius: 16, borderWidth: 2, depth: 3),
      child: Row(children: [
        Icon(icon, color: TouchlyColors.cardBlue, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value,
                style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.ink, fontSize: 19, fontWeight: FontWeight.w800, height: 1.1)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: TouchlyColors.ink.withOpacity(0.6), fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  Nouveautés — composant générique
// ─────────────────────────────────────────────
@immutable
// ─────────────────────────────────────────────
//  Jeu physique — carte "Offrir"
// ─────────────────────────────────────────────
class PhysicalGameCard extends StatefulWidget {
  final VoidCallback onGift;
  const PhysicalGameCard({super.key, required this.onGift});

  @override
  State<PhysicalGameCard> createState() => _PhysicalGameCardState();
}

class _PhysicalGameCardState extends State<PhysicalGameCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 6))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: CustomPaint(
          painter: const RaysPainter(
            base: TouchlyColors.questionRed,
            light: Color(0xFFF07A66),
            dark: Color(0xFFD43C28),
            center: Offset(0.5, 0.3),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StickyHandsScene(grab: _pressed),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const StickerBadge(label: 'LE JEU EN VRAI', icon: Icons.style_rounded, fontSize: 11, angle: -0.03),
              ]),
              const SizedBox(height: 8),
              const Text(
                'Touchly, aussi autour de la table',
                style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 19, fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))]),
              ),
              const SizedBox(height: 4),
              const Text(
                'Cartes, mains élastiques et fous rires : le cadeau parfait pour vos soirées.',
                style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              YellowButton(
                label: 'Offrir le jeu physique Touchly',
                icon: Icons.card_giftcard_rounded,
                onTap: widget.onGift,
                onPressChanged: (v) => setState(() => _pressed = v),
              ),
            ]),
          ),
        ]),
        ),
      ),
    );
  }
}

class EmptyThemesCard extends StatelessWidget {
  final VoidCallback onDiscover;
  const EmptyThemesCard({super.key, required this.onDiscover});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onDiscover,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
        child: Row(children: [
          Container(
            width: 52, height: 52,
            decoration: touchlySticker(color: TouchlyColors.yellow, shape: BoxShape.circle, depth: 3),
            child: const Icon(Icons.add_rounded, color: TouchlyColors.ink, size: 28),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Aucun thème pour le moment',
                  style: TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
              SizedBox(height: 3),
              Text('Ajoute des thèmes pour commencer à jouer',
                  style: TextStyle(color: TouchlyColors.textSub, fontSize: 12)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: TouchlyColors.yellow),
        ]),
      ),
    );
  }
}

class ThemesLoading extends StatelessWidget {
  const ThemesLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(2, (i) => Container(
        height: 78,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(22),
        ),
        child: i == 0
            ? const Center(
                child: SizedBox(
                  width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: TouchlyColors.yellow),
                ),
              )
            : null,
      )),
    );
  }
}

// ─────────────────────────────────────────────
//  Explorer
// ─────────────────────────────────────────────
class ExploreCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const ExploreCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 132,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 5))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Stack(children: [
            Positioned.fill(
              child: CustomPaint(
                painter: RaysPainter(
                  base: color,
                  light: Color.lerp(color, Colors.white, 0.22)!,
                  dark: Color.lerp(color, TouchlyColors.ink, 0.12)!,
                  center: const Offset(0.9, 0.9),
                  rays: 26,
                ),
              ),
            ),
            // Grande icône décorative en filigrane
            Positioned(
              right: -14, bottom: -18,
              child: Icon(icon, size: 96, color: Colors.white.withOpacity(0.22)),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 42, height: 42,
                  decoration: touchlySticker(color: Colors.white, radius: 13, borderWidth: 2, depth: 2.5),
                  child: Icon(icon, color: color == TouchlyColors.yellow ? TouchlyColors.ink : color, size: 23),
                ),
                const Spacer(),
                Row(children: [
                  Expanded(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: TouchlyFonts.card,
                          color: TouchlyColors.onColor(color),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        )),
                  ),
                  Icon(Icons.arrow_forward_rounded, color: TouchlyColors.onColor(color), size: 18),
                ]),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: TouchlyColors.onColor(color).withOpacity(0.85), fontSize: 11.5, fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Points Touchly (sans niveaux)
// ─────────────────────────────────────────────
class PointsCard extends StatelessWidget {
  final int balance;
  final int themeCount;
  final int questionCount;
  final int extensionCredits;
  final String packPrice;
  final VoidCallback onBuyPoints;
  final VoidCallback onOpenStore;

  const PointsCard({
    super.key,
    required this.balance,
    required this.themeCount,
    required this.questionCount,
    required this.extensionCredits,
    required this.packPrice,
    required this.onBuyPoints,
    required this.onOpenStore,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 54, height: 54,
            decoration: touchlySticker(color: TouchlyColors.yellow, shape: BoxShape.circle, depth: 3.5),
            child: const Icon(Icons.bolt_rounded, color: TouchlyColors.ink, size: 32),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Points Touchly',
                  style: TextStyle(color: TouchlyColors.textSub, fontSize: 12, fontWeight: FontWeight.w700)),
              TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: balance),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Text('$v pts',
                    style: const TextStyle(fontFamily: TouchlyFonts.card, 
                        color: TouchlyColors.yellow, fontSize: 26, fontWeight: FontWeight.w900, height: 1.1)),
              ),
            ]),
          ),
          Pressable(
            onTap: onBuyPoints,
            child: Transform.rotate(
              angle: 0.04,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: touchlySticker(color: TouchlyColors.yellow, radius: 14, depth: 3.5),
                child: Column(children: [
                  const Text('+1000 pts',
                      style: TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 15)),
                  Text(packPrice,
                      style: const TextStyle(color: TouchlyColors.ink, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        // Comment gagner des points : paliers d'une partie
        Row(children: [
          Icon(Icons.sports_esports_rounded, size: 15, color: TouchlyColors.textSub.withOpacity(0.85)),
          const SizedBox(width: 6),
          const Expanded(
            child: Text('Une partie rapporte jusqu\'à 50 pts',
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          for (final t in const [['50 %', '+25'], ['75 %', '+35'], ['100 %', '+50']]) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: touchlySticker(color: Colors.white, radius: 8, borderWidth: 1.5, depth: 1.5),
              child: Text('${t[0]} ${t[1]}',
                  style: const TextStyle(color: TouchlyColors.ink, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _StatTile(icon: Icons.style_rounded, value: '$themeCount', label: 'Thèmes débloqués')),
          const SizedBox(width: 10),
          Expanded(child: _StatTile(icon: Icons.quiz_rounded, value: '$questionCount', label: 'Questions dispo')),
        ]),
        if (extensionCredits > 0) ...[
          const SizedBox(height: 10),
          Pressable(
            onTap: onOpenStore,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: touchlySticker(color: TouchlyColors.cardGreen, radius: 14, depth: 3),
              child: Row(children: [
                const Text('🎁', style: TextStyle(fontSize: 15)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    extensionCredits > 1
                        ? '$extensionCredits extensions de questions à débloquer'
                        : '1 extension de questions à débloquer',
                    style: const TextStyle(color: TouchlyColors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 22),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  Mes thèmes — avec la barre des questions disponibles
// ─────────────────────────────────────────────
/// Mes thèmes en grille de 2 colonnes. Repliée : 5 thèmes + la tuile
/// « Plus de thèmes ». Un bouton déplie le reste sans quitter l'accueil.
class ThemeGrid extends StatefulWidget {
  final List<AppTheme> themes;
  final Map<String, ThemeProgress> progress;
  final ValueChanged<AppTheme> onPlay;
  final VoidCallback onStore;

  const ThemeGrid({
    super.key,
    required this.themes,
    required this.progress,
    required this.onPlay,
    required this.onStore,
  });

  @override
  State<ThemeGrid> createState() => _ThemeGridState();
}

class _ThemeGridState extends State<ThemeGrid> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    // 2 colonnes sur téléphone, 3 sur tablette (largeur de contenu ≥ 600).
    return LayoutBuilder(builder: (context, c) => _grid(c.maxWidth >= 600 ? 3 : 2));
  }

  Widget _grid(int columns) {
    // Replié : 3 lignes (la dernière case = « Plus de thèmes »).
    final collapsed = columns * 3 - 1;
    final all = widget.themes;
    final canFold = all.length > collapsed;
    final shown = _expanded || !canFold ? all : all.take(collapsed).toList();
    final cells = <Widget>[
      for (var i = 0; i < shown.length; i++)
        ThemeGridTile(
          theme: shown[i],
          progress: widget.progress[shown[i].id],
          onPlay: () => widget.onPlay(shown[i]),
          onExtend: widget.onStore,
        ),
      StoreMoreTile(onTap: widget.onStore),
    ];

    return Column(children: [
      AnimatedSize(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 160,
          ),
          children: cells,
        ),
      ),
      if (canFold) ...[
        const SizedBox(height: 12),
        Pressable(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: TouchlyColors.ink.withOpacity(0.35),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.6), width: 2),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(
                _expanded ? 'Réduire' : 'Voir mes ${all.length} thèmes',
                style: const TextStyle(fontFamily: TouchlyFonts.display, color: Colors.white, fontSize: 14.5),
              ),
              const SizedBox(width: 4),
              Icon(_expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                  color: TouchlyColors.yellow, size: 22),
            ]),
          ),
        ),
      ],
    ]);
  }
}

/// Une tuile de thème : vignette, nom, avancement, bouton jouer.
class ThemeGridTile extends StatelessWidget {
  final AppTheme theme;
  final ThemeProgress? progress;
  final VoidCallback onPlay;
  final VoidCallback onExtend;

  const ThemeGridTile({
    super.key,
    required this.theme,
    required this.progress,
    required this.onPlay,
    required this.onExtend,
  });

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final accent = theme.accentColor ?? TouchlyColors.accentFor(theme.name);
    final fill = accent == TouchlyColors.yellow ? TouchlyColors.brandYellowDeep : accent;
    final ratio = p?.ratio ?? 0.0;
    final locked = p == null ? 0 : (p.totalQuestions - p.availableQuestions).clamp(0, 1 << 30);
    final canExtend = locked > 0;

    return Pressable(
      onTap: onPlay,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 11),
        decoration: touchlySticker(color: Colors.white, radius: 20, depth: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              ThemeThumb(theme: theme, size: 46, radius: 14),
              if (theme.isAdult) const Positioned(right: -6, bottom: -4, child: AdultBadge()),
              if (p != null && p.isStarter)
                Positioned(
                  right: -8,
                  bottom: -5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: touchlySticker(color: TouchlyColors.cardGreen, radius: 6, borderWidth: 1.5, depth: 1),
                    child: const Text('OFFERT',
                        style: TextStyle(fontFamily: TouchlyFonts.display, color: Colors.white, fontSize: 8.5)),
                  ),
                ),
            ]),
            const Spacer(),
            Container(
              width: 38,
              height: 38,
              decoration: touchlySticker(color: TouchlyColors.yellow, shape: BoxShape.circle, depth: 3),
              child: const Icon(Icons.play_arrow_rounded, color: TouchlyColors.ink, size: 24),
            ),
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              theme.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: TouchlyFonts.card,
                color: TouchlyColors.ink,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ),
          Row(children: [
            Icon(Icons.quiz_rounded, size: 13, color: TouchlyColors.ink.withOpacity(0.55)),
            const SizedBox(width: 3),
            Expanded(
              child: Text(
                p == null ? '—' : '${p.availableQuestions} / ${p.totalQuestions}',
                maxLines: 1,
                style: TextStyle(color: TouchlyColors.ink.withOpacity(0.7), fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
            if (canExtend)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onExtend,
                child: Text('+$locked',
                    style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.cardBlue, fontSize: 13)),
              ),
          ]),
          const SizedBox(height: 5),
          LayoutBuilder(builder: (context, c) {
            return Container(
              height: 9,
              decoration: BoxDecoration(
                color: TouchlyColors.ink.withOpacity(0.08),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: TouchlyColors.ink, width: 1.5),
              ),
              alignment: Alignment.centerLeft,
              child: Container(
                width: (c.maxWidth - 3) * ratio,
                decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(4)),
              ),
            );
          }),
        ]),
      ),
    );
  }
}

/// Dernière case de la grille : raccourci vers la boutique.
class StoreMoreTile extends StatelessWidget {
  final VoidCallback onTap;
  const StoreMoreTile({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: TouchlyColors.ink.withOpacity(0.3),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: TouchlyColors.yellow, width: 2.5),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 48,
            height: 48,
            decoration: touchlySticker(color: TouchlyColors.yellow, shape: BoxShape.circle, depth: 3),
            child: const Icon(Icons.add_rounded, color: TouchlyColors.ink, size: 30),
          ),
          const SizedBox(height: 10),
          const Text('Plus de thèmes',
              style: TextStyle(
                fontFamily: TouchlyFonts.card,
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 1.5))],
              )),
          const SizedBox(height: 2),
          const Text('dans la boutique',
              style: TextStyle(color: TouchlyColors.yellow, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// Bloc Boutique mis en avant : carte rouge à rayons, aperçu des
/// derniers thèmes sortis, pastille « nouveautés ».
class StoreHomeCard extends StatelessWidget {
  final List<AppTheme> preview; // derniers thèmes sortis, non possédés
  final int newCount;
  final VoidCallback onTap;

  /// Thème mis à l'honneur (Spicy 18+ tant qu'il n'est pas débloqué).
  final AppTheme? spotlight;

  const StoreHomeCard({
    super.key,
    required this.preview,
    required this.newCount,
    required this.onTap,
    this.spotlight,
  });

  @override
  Widget build(BuildContext context) {
    final shown = preview.take(3).toList();
    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 6))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: CustomPaint(
            painter: const RaysPainter(
              base: TouchlyColors.cardRed,
              light: Color(0xFFF47C69),
              dark: Color(0xFFDC4330),
              center: Offset(0.9, 0.2),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: touchlySticker(color: Colors.white, shape: BoxShape.circle, depth: 3),
                    child: const Icon(Icons.storefront_rounded, color: TouchlyColors.cardRed, size: 27),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: StickerBadge(
                            label: spotlight != null
                                ? '${spotlight!.name.toUpperCase()} EST LÀ'
                                : newCount > 0
                                    ? '$newCount NOUVEAUTÉ${newCount > 1 ? 'S' : ''}'
                                    : 'BOUTIQUE',
                            icon: spotlight != null
                                ? Icons.local_fire_department_rounded
                                : newCount > 0
                                    ? Icons.auto_awesome_rounded
                                    : Icons.bolt_rounded,
                            fontSize: 11,
                            angle: -0.03,
                          ),
                        ),
                        if (spotlight != null) ...[const SizedBox(width: 6), const AdultBadge()],
                      ]),
                      const SizedBox(height: 6),
                      const Text('La boutique Touchly',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TouchlyFonts.card,
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))],
                          )),
                    ]),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  spotlight != null
                      ? '🔥 Le quiz le plus chaud de Touchly vient d\'arriver, entre adultes uniquement.'
                      : newCount > 0
                          ? 'De nouveaux univers viennent d\'arriver !'
                          : 'Nouveaux thèmes et questions bonus, à débloquer avec tes points.',
                  style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  if (shown.isNotEmpty)
                    SizedBox(
                      width: 28.0 * (shown.length - 1) + 48,
                      height: 44,
                      child: Stack(clipBehavior: Clip.none, children: [
                        for (var i = 0; i < shown.length; i++)
                          Positioned(
                            left: 28.0 * i,
                            child: Transform.rotate(
                              angle: (i.isEven ? -1 : 1) * 0.1,
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: touchlySticker(color: Colors.white, radius: 12, borderWidth: 2, depth: 2.5),
                                child: Center(child: Text(shown[i].emoji, style: const TextStyle(fontSize: 21))),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  const Spacer(),
                  StickerButton(
                    label: 'Découvrir',
                    icon: Icons.arrow_forward_rounded,
                    height: 44,
                    expand: false,
                    onTap: onTap,
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// « Mes points » : le détail (paliers, pack, statistiques) s'ouvre en
/// feuille depuis le solde de la barre du haut.
Future<void> showPointsSheet(
  BuildContext context, {
  required int balance,
  required int themeCount,
  required int questionCount,
  required int extensionCredits,
  required String packPrice,
  required VoidCallback onBuyPoints,
  required VoidCallback onOpenStore,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 14),
          const Text('Mes points Touchly',
              style: TextStyle(
                fontFamily: TouchlyFonts.card,
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w800,
                shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
              )),
          const SizedBox(height: 14),
          PointsCard(
            balance: balance,
            themeCount: themeCount,
            questionCount: questionCount,
            extensionCredits: extensionCredits,
            packPrice: packPrice,
            onBuyPoints: () {
              Navigator.pop(ctx);
              onBuyPoints();
            },
            onOpenStore: () {
              Navigator.pop(ctx);
              onOpenStore();
            },
          ),
        ]),
      ),
    ),
  );
}

/// Notification dans l'appli : un ou plusieurs nouveaux thèmes sont sortis.
/// Renvoie true si le joueur veut aller voir la boutique.
Future<bool> showNewThemesPopup(BuildContext context, List<AppTheme> themes) async {
  final shown = themes.take(3).toList();
  final many = themes.length > 1;
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 7))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: CustomPaint(
            painter: const RaysPainter(
              base: TouchlyColors.questionBlue,
              light: Color(0xFF94BEF3),
              dark: Color(0xFF4A82D1),
              center: Offset(0.5, 0.3),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const StickerBadge(label: 'NOUVEAU', icon: Icons.auto_awesome_rounded, fontSize: 14, angle: -0.05),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < shown.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Transform.rotate(
                        angle: (i - (shown.length - 1) / 2) * 0.12,
                        child: ThemeThumb(theme: shown[i], size: shown.length == 1 ? 84 : 62, radius: 20),
                      ),
                    ),
                ]),
                const SizedBox(height: 14),
                StrokeText(
                  many ? '${themes.length} nouveaux thèmes !' : shown.first.name,
                  strokeColor: Colors.white,
                  strokeWidth: 6,
                  maxLines: 2,
                  style: const TextStyle(
                    fontFamily: TouchlyFonts.card,
                    fontWeight: FontWeight.w800,
                    fontSize: 25,
                    color: TouchlyColors.ink,
                  ),
                ),
                if (!many && shown.first.isAdult) ...[
                  const SizedBox(height: 6),
                  const AdultBadge(large: true),
                ],
                const SizedBox(height: 8),
                Text(
                  many
                      ? shown.map((t) => '${t.emoji} ${t.name}').join(' · ')
                      : 'Ce nouveau thème vient d\'arriver dans la boutique : ⚡ ${shown.first.pointPrice} pts.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: TouchlyColors.ink, fontSize: 14, height: 1.35, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 18),
                StickerButton(
                  label: 'Voir la boutique',
                  icon: Icons.storefront_rounded,
                  onTap: () => Navigator.pop(ctx, true),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Plus tard', style: TextStyle(color: TouchlyColors.ink)),
                ),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
  return res ?? false;
}

/// Bonus crédité grâce au code de la boîte Touchly (activé sur le site).
Future<void> showBoxRewardPopup(BuildContext context, {required int points, required bool vip}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 7))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: CustomPaint(
            painter: const RaysPainter(
              base: TouchlyColors.brandYellow,
              light: Color(0xFFFDE46B),
              dark: Color(0xFFF2C40F),
              center: Offset(0.5, 0.3),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                StickerBadge(
                  label: vip ? 'BONUS VIP' : 'BONUS',
                  icon: Icons.card_giftcard_rounded,
                  fontSize: 14,
                  angle: -0.05,
                ),
                const SizedBox(height: 14),
                const Text('🎁', style: TextStyle(fontSize: 54)),
                const SizedBox(height: 6),
                StrokeText(
                  '+$points points',
                  strokeColor: Colors.white,
                  strokeWidth: 6,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: TouchlyFonts.display,
                    fontSize: 34,
                    color: TouchlyColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Le bonus de ta boîte Touchly est activé : tes points sont sur ton compte. Bonne partie !',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: TouchlyColors.ink, fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 18),
                StickerButton(
                  label: 'Super !',
                  icon: Icons.check_rounded,
                  color: TouchlyColors.ink,
                  textColor: TouchlyColors.yellow,
                  onTap: () => Navigator.pop(ctx),
                ),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
}
