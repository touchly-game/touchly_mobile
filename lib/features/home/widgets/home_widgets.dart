import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:touchly/core/models/app_theme.dart';

import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';
import 'package:touchly/features/economy/widgets/questions_progress_bar.dart';
import 'package:touchly/features/home/widgets/sticky_hands.dart';

// ─────────────────────────────────────────────
//  Briques réutilisables
// ─────────────────────────────────────────────

// ─────────────────────────────────────────────
//  En-tête
// ─────────────────────────────────────────────
class HomeHeader extends StatelessWidget {
  final String firstName;
  final String displayName;
  final String initials;
  final VoidCallback onAvatarTap;

  const HomeHeader({
    super.key,
    required this.firstName,
    required this.displayName,
    required this.initials,
    required this.onAvatarTap,
  });

  String get _greeting {
    final h = DateTime.now().hour;
    if (h >= 18 || h < 5) return 'Bonsoir';
    return 'Salut';
  }

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Container(
        width: 54,
        height: 54,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withOpacity(0.08),
          border: Border.all(color: TouchlyColors.yellow.withOpacity(0.35)),
          boxShadow: [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.2), blurRadius: 14)],
        ),
        child: Image.asset('lib/assets/images/logo_touchly.png', fit: BoxFit.contain),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            firstName.isNotEmpty ? '$_greeting $firstName 👋' : '$_greeting 👋',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: TouchlyColors.white, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Row(children: [
            // Signature Touchly : les 4 couleurs des mains
            for (final c in TouchlyColors.handColors)
              Container(
                width: 7, height: 7,
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
              ),
            const SizedBox(width: 2),
            const Flexible(
              child: Text(
                'Prêt pour une partie ?',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
        ]),
      ),
      const SizedBox(width: 10),
      Semantics(
        button: true,
        label: 'Compte ${displayName.isNotEmpty ? displayName : 'Joueur'}',
        child: Pressable(
          onTap: onAvatarTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(colors: [TouchlyColors.yellow, TouchlyColors.yellowDeep]),
              border: Border.all(color: Colors.white.withOpacity(0.5), width: 2),
            ),
            child: Center(
              child: initials.isNotEmpty && initials != '?'
                  ? Text(initials,
                      style: const TextStyle(color: TouchlyColors.navy, fontSize: 14, fontWeight: FontWeight.w900))
                  : const Icon(Icons.person_rounded, color: TouchlyColors.navy, size: 20),
            ),
          ),
        ),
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
                  style: const TextStyle(
                    color: TouchlyColors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.4,
                  )),
              const SizedBox(height: 4),
              Text(
                t != null ? 'Question $next sur $t' : 'Prochaine étape : question $next',
                style: const TextStyle(color: TouchlyColors.yellow, fontSize: 13, fontWeight: FontWeight.w800),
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
                  style: const TextStyle(
                    color: TouchlyColors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.4,
                  )),
              if (theme.description != null) ...[
                const SizedBox(height: 4),
                Text(theme.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, height: 1.35)),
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
        const Text('Prêt à jouer ?',
            style: TextStyle(color: TouchlyColors.white, fontSize: 21, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        const Text('Débloque ton premier thème et lance la soirée.',
            style: TextStyle(color: TouchlyColors.textSub, fontSize: 13, height: 1.35)),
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
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF2A6BF0).withOpacity(0.55),
            const Color(0xFF0D3A8E).withOpacity(0.55),
          ],
        ),
        border: Border.all(color: TouchlyColors.yellow.withOpacity(0.28)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 30, offset: const Offset(0, 14)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(children: [
          // Lueur jaune décorative
          Positioned(
            top: -60, right: -40,
            child: Container(
              width: 180, height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [TouchlyColors.yellow.withOpacity(0.22), TouchlyColors.yellow.withOpacity(0)]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: TouchlyColors.yellow.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: TouchlyColors.yellow.withOpacity(0.35)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(badgeIcon, size: 13, color: TouchlyColors.yellow),
                  const SizedBox(width: 5),
                  Text(badgeLabel,
                      style: const TextStyle(
                        color: TouchlyColors.yellow, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.9,
                      )),
                ]),
              ),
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
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: TouchlyColors.textSub),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11, fontWeight: FontWeight.w700)),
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
      decoration: BoxDecoration(
        color: TouchlyColors.bgDark.withOpacity(0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Icon(icon, color: TouchlyColors.textSub.withOpacity(0.8), size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value,
                style: const TextStyle(color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900, height: 1.1)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 10.5, fontWeight: FontWeight.w600)),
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
class NewsItem {
  final String tag;
  final String title;
  final String subtitle;
  final String? emoji;
  final String? imageUrl;
  final Color accent;
  final VoidCallback onTap;

  const NewsItem({
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.emoji,
    this.imageUrl,
    this.accent = TouchlyColors.yellow,
  });
}

class NewsStrip extends StatelessWidget {
  final List<NewsItem> items;
  const NewsStrip({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    if (items.length == 1) return _NewsCard(item: items.first);
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        physics: const BouncingScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) => SizedBox(
          width: MediaQuery.sizeOf(context).width * 0.78,
          child: _NewsCard(item: items[i]),
        ),
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  final NewsItem item;
  const _NewsCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final visual = item.imageUrl != null
        ? Image.network(item.imageUrl!, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Center(child: Text(item.emoji ?? '✨', style: const TextStyle(fontSize: 24))))
        : Center(child: Text(item.emoji ?? '✨', style: const TextStyle(fontSize: 24)));

    return Pressable(
      onTap: item.onTap,
      child: Container(
        height: 84,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [item.accent.withOpacity(0.16), Colors.white.withOpacity(0.04)],
          ),
          border: Border.all(color: item.accent.withOpacity(0.35)),
        ),
        child: Row(children: [
          Container(
            width: 56, height: 56,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: visual,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: item.accent.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(item.tag,
                      style: TextStyle(color: item.accent, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
                ),
                const SizedBox(height: 4),
                Text(item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
                Text(item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5)),
              ],
            ),
          ),
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle, color: item.accent.withOpacity(0.18)),
            child: Icon(Icons.arrow_forward_rounded, color: item.accent, size: 16),
          ),
        ]),
      ),
    );
  }
}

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
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0F3FA8), Color(0xFF0A2A6E)],
        ),
        border: Border.all(color: TouchlyColors.yellow.withOpacity(0.45), width: 1.4),
        boxShadow: [
          BoxShadow(color: TouchlyColors.yellow.withOpacity(0.14), blurRadius: 30, offset: const Offset(0, 10)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StickyHandsScene(grab: _pressed),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: TouchlyColors.yellow.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text('LE JEU EN VRAI',
                      style: TextStyle(color: TouchlyColors.yellow, fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.9)),
                ),
              ]),
              const SizedBox(height: 8),
              const Text(
                'Touchly, aussi autour de la table',
                style: TextStyle(color: TouchlyColors.white, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.3),
              ),
              const SizedBox(height: 4),
              const Text(
                'Cartes, mains élastiques et fous rires : le cadeau parfait pour vos soirées.',
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, height: 1.4),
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
            decoration: BoxDecoration(color: TouchlyColors.yellow.withOpacity(0.12), shape: BoxShape.circle),
            child: const Icon(Icons.add_rounded, color: TouchlyColors.yellow, size: 28),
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
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color.withOpacity(0.30), color.withOpacity(0.08)],
          ),
          border: Border.all(color: color.withOpacity(0.40)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(children: [
            // Grande icône décorative en filigrane
            Positioned(
              right: -14, bottom: -18,
              child: Icon(icon, size: 96, color: color.withOpacity(0.14)),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 42, height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    color: color.withOpacity(0.25),
                    border: Border.all(color: color.withOpacity(0.5)),
                  ),
                  child: Icon(icon, color: Color.lerp(color, Colors.white, 0.35), size: 22),
                ),
                const Spacer(),
                Row(children: [
                  Expanded(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                  ),
                  Icon(Icons.arrow_forward_rounded, color: Color.lerp(color, Colors.white, 0.4), size: 16),
                ]),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5)),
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
            width: 52, height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: TouchlyColors.primaryButtonGradient,
              boxShadow: [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.35), blurRadius: 14)],
            ),
            child: const Icon(Icons.bolt_rounded, color: TouchlyColors.navy, size: 30),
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
                    style: const TextStyle(
                        color: TouchlyColors.yellow, fontSize: 26, fontWeight: FontWeight.w900, height: 1.1)),
              ),
            ]),
          ),
          Pressable(
            onTap: onBuyPoints,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: TouchlyColors.yellow.withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: TouchlyColors.yellow.withOpacity(0.45)),
              ),
              child: Column(children: [
                const Text('+1000 pts',
                    style: TextStyle(color: TouchlyColors.yellow, fontSize: 12.5, fontWeight: FontWeight.w900)),
                Text(packPrice,
                    style: const TextStyle(color: TouchlyColors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ]),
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
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.07),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('${t[0]} ${t[1]}',
                  style: const TextStyle(color: TouchlyColors.yellow, fontSize: 10, fontWeight: FontWeight.w900)),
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
              decoration: BoxDecoration(
                color: TouchlyColors.success.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TouchlyColors.success.withOpacity(0.35)),
              ),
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
                const Icon(Icons.chevron_right_rounded, color: TouchlyColors.success, size: 20),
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
class ThemeTile extends StatelessWidget {
  final AppTheme theme;
  final ThemeProgress? progress;
  final VoidCallback onPlay;
  final VoidCallback? onExtend;

  const ThemeTile({
    super.key,
    required this.theme,
    required this.onPlay,
    this.progress,
    this.onExtend,
  });

  @override
  Widget build(BuildContext context) {
    final accent = theme.accentColor ?? TouchlyColors.accentFor(theme.name);
    final p = progress;
    return Pressable(
      onTap: onPlay,
      pressedScale: 0.98,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(colors: [accent.withOpacity(0.14), Colors.white.withOpacity(0.04)]),
          border: Border.all(color: Colors.white.withOpacity(0.10)),
        ),
        child: Column(children: [
          Row(children: [
            ThemeThumb(theme: theme, size: 56, radius: 18),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(theme.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                  ),
                  if (p != null && p.isStarter) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: TouchlyColors.success.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('OFFERT',
                          style: TextStyle(
                              color: TouchlyColors.success, fontSize: 8.5,
                              fontWeight: FontWeight.w900, letterSpacing: 0.6)),
                    ),
                  ],
                ]),
                if (theme.description != null) ...[
                  const SizedBox(height: 2),
                  Text(theme.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12)),
                ],
              ]),
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: 'Jouer à ${theme.name}',
              child: Container(
                width: 46, height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: TouchlyColors.primaryButtonGradient,
                  boxShadow: [
                    BoxShadow(color: TouchlyColors.yellow.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4)),
                  ],
                ),
                child: const Icon(Icons.play_arrow_rounded, color: TouchlyColors.navy, size: 26),
              ),
            ),
          ]),
          if (p != null) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: QuestionsProgressBar(progress: p, accent: accent),
            ),
            if (!p.isComplete && onExtend != null)
              Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onExtend,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, right: 4),
                    child: Text(
                      '+${p.nextExtensionGain} questions · ${EconomyRules.extensionCost} pts',
                      style: const TextStyle(
                          color: TouchlyColors.yellow, fontSize: 11.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
          ],
        ]),
      ),
    );
  }
}
