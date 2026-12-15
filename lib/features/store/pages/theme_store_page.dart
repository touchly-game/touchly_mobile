import 'package:flutter/material.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/services/new_themes_tracker.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/adult_content_gate.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/unlock_flow.dart';
import 'package:touchly/features/economy/widgets/unlock_button.dart';
import 'package:touchly/features/economy/data/points_purchase_service.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';
import 'package:touchly/features/economy/models/wallet.dart';
import 'package:touchly/features/economy/widgets/buy_points_sheet.dart';
import 'package:touchly/features/economy/widgets/economy_widgets.dart';
import 'package:touchly/features/economy/widgets/questions_progress_bar.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

/// Boutique : tout se débloque avec les points Touchly gagnés en jouant
/// (ou achetés : 1000 pts pour 1,99 €).
///
/// 1. Débloquer un thème : 100 pts (50 % de ses questions)
/// 2. Extension : +25 questions pour 50 pts — 1 extension par thème débloqué
class ThemeStorePage extends StatefulWidget {
  const ThemeStorePage({super.key});

  @override
  State<ThemeStorePage> createState() => _ThemeStorePageState();
}

class _ThemeStorePageState extends State<ThemeStorePage> {
  final _repo = EconomyRepository.instance;
  final _lockedKey = GlobalKey();

  List<AppTheme> _themes = [];
  Map<String, ThemeProgress> _progress = {};
  Wallet _wallet = Wallet.empty;
  bool _loading = true;
  String? _busyId;

  /// Thèmes sortis depuis la dernière visite (badge « NOUVEAU »).
  Set<String> _newIds = {};
  bool _seenChecked = false;

  /// Thème qui vient d'être débloqué (petite animation dans "Mes thèmes").
  String? _justUnlockedId;
  String _packPrice = EconomyRules.pointsPackFallbackPrice;

  @override
  void initState() {
    super.initState();
    _load();
    PointsPurchaseService.instance.loadProduct().then((_) {
      if (mounted) setState(() => _packPrice = PointsPurchaseService.instance.displayPrice);
    });
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _repo.fetchActiveThemes(),
        _repo.fetchThemeProgress(),
        _repo.fetchWallet(),
      ]);
      if (!mounted) return;
      setState(() {
        _themes = results[0] as List<AppTheme>;
        _progress = results[1] as Map<String, ThemeProgress>;
        _wallet = results[2] as Wallet;
      });
      if (!_seenChecked) {
        _seenChecked = true;
        final fresh = await NewThemesTracker.instance.unseen(_themes, _progress.keys.toSet());
        await NewThemesTracker.instance.markSeen(_themes.map((t) => t.id));
        if (mounted) setState(() => _newIds = fresh.map((t) => t.id).toSet());
      }
    } catch (e) {
      debugPrint('Store load: $e');
      if (mounted) showTouchlySnack(context, 'Erreur lors du chargement.', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<AppTheme> get _locked => _themes.where((t) => !_progress.containsKey(t.id)).toList();
  List<AppTheme> get _owned => _themes.where((t) => _progress.containsKey(t.id)).toList();

  /// Thème Spicy (18+) mis en avant tant qu'il n'est pas débloqué.
  AppTheme? get _spicy {
    for (final t in _locked) {
      if (t.isAdult) return t;
    }
    return null;
  }

  /// Derniers thèmes sortis, pas encore débloqués (les plus récents d'abord).
  /// Spicy a déjà sa bannière : il n'est pas répété ici.
  List<AppTheme> get _latest => _locked.where((t) => t.id != _spicy?.id).take(6).toList();

  // ── Actions ─────────────────────────────────────────────

  Future<void> _unlockTheme(AppTheme theme) async {
    final result = await UnlockFlow.unlockTheme(
      context,
      theme,
      balance: _wallet.balance,
      onBusy: (busy) => setState(() => _busyId = busy ? theme.id : null),
      onBuyPoints: _buyPoints,
    );
    if (result?.ok == true && mounted) {
      setState(() => _justUnlockedId = theme.id);
      await _load();
    }
  }

  Future<void> _unlockExtension(AppTheme theme, ThemeProgress progress) async {
    final result = await UnlockFlow.unlockExtension(
      context,
      theme,
      progress,
      wallet: _wallet,
      onBusy: (busy) => setState(() => _busyId = busy ? theme.id : null),
      onBuyPoints: _buyPoints,
      onUnlockTheme: _scrollToLocked,
    );
    if (result?.ok == true && mounted) {
      setState(() => _justUnlockedId = theme.id);
      await _load();
    }
  }

  Future<void> _buyPoints() async {
    final balance = await showBuyPointsSheet(context);
    if (balance != null && mounted) {
      showTouchlySnack(context, '+${EconomyRules.pointsPackAmount} pts ajoutés !');
      _load();
    }
  }

  void _scrollToLocked() {
    final ctx = _lockedKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    }
  }

  // ── UI ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TouchlyColors.bgDeep,
      body: TouchlyBackground(
        child: SafeArea(
          bottom: false,
          child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.content,
                child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(children: [
                const TouchlyBackButton(),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Boutique',
                      style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 22, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
                ),
                PointsBadge(balance: _wallet.balance, onTap: _buyPoints),
              ]),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: TouchlyColors.yellow, strokeWidth: 2.5))
                  : RefreshIndicator(
                      color: TouchlyColors.navy,
                      backgroundColor: TouchlyColors.yellow,
                      onRefresh: _load,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                        children: [
                          if (_spicy != null) ...[
                            _SpicyHero(
                              theme: _spicy!,
                              isNew: _newIds.contains(_spicy!.id),
                              state: UnlockFlow.themeButtonState(_spicy!, _wallet.balance, busy: _busyId == _spicy!.id),
                              onUnlock: () => _unlockTheme(_spicy!),
                            ),
                            const SizedBox(height: 22),
                          ],
                          if (_latest.isNotEmpty) ...[
                            const SectionHeader(title: 'Nouveautés'),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 238,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                clipBehavior: Clip.none,
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.only(bottom: 8),
                                itemCount: _latest.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 12),
                                itemBuilder: (_, i) {
                                  final t = _latest[i];
                                  return _NewThemeCard(
                                    theme: t,
                                    isNew: _newIds.contains(t.id),
                                    state: UnlockFlow.themeButtonState(t, _wallet.balance, busy: _busyId == t.id),
                                    onUnlock: () => _unlockTheme(t),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          _HowItWorksCard(extensionCredits: _wallet.extensionCredits),
                          const SizedBox(height: 14),
                          _BuyPointsCard(price: _packPrice, onTap: _buyPoints),
                          const SizedBox(height: 26),
                          SectionHeader(title: 'Débloquer un thème', count: _locked.length),
                          SizedBox(key: _lockedKey, height: 12),
                          if (_locked.isEmpty)
                            const _InfoLine(text: 'Bravo, tu as débloqué tous les thèmes ! 🎉')
                          else
                            ..._locked.map((t) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _LockedThemeCard(
                                    theme: t,
                                    balance: _wallet.balance,
                                    state: UnlockFlow.themeButtonState(t, _wallet.balance, busy: _busyId == t.id),
                                    onUnlock: () => _unlockTheme(t),
                                  ),
                                )),
                          const SizedBox(height: 22),
                          SectionHeader(title: 'Mes thèmes · questions', count: _owned.length),
                          const SizedBox(height: 12),
                          ..._owned.map((t) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _OwnedThemeCard(
                                  key: ValueKey('owned-${t.id}'),
                                  theme: t,
                                  progress: _progress[t.id]!,
                                  balance: _wallet.balance,
                                  state: UnlockFlow.extensionButtonState(
                                      _progress[t.id]!, _wallet, busy: _busyId == t.id),
                                  justUnlocked: _justUnlockedId == t.id,
                                  onExtend: () => _unlockExtension(t, _progress[t.id]!),
                                ),
                              )),
                        ],
                      ),
                    ),
            ),
          ]),
              ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Cartes
// ─────────────────────────────────────────────

class _HowItWorksCard extends StatelessWidget {
  final int extensionCredits;
  const _HowItWorksCard({required this.extensionCredits});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Comment ça marche ?',
            style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 17, fontWeight: FontWeight.w800, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
        const SizedBox(height: 10),
        const _Step(n: '1', text: 'Joue : une partie complète rapporte jusqu\'à ${EconomyRules.pointsFullGame} pts'),
        const _Step(n: '2', text: 'Débloque un thème : ${EconomyRules.themeUnlockCost} pts (50 % des questions)'),
        const _Step(
            n: '3',
            text: 'Chaque thème débloqué donne droit à 1 extension : '
                '+${EconomyRules.extensionSize} questions pour ${EconomyRules.extensionCost} pts'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: touchlySticker(
            color: extensionCredits > 0 ? TouchlyColors.cardGreen : Colors.white,
            radius: 12,
            borderWidth: 2,
            depth: 2.5,
          ),
          child: Text(
            extensionCredits > 0
                ? '🎁  Extensions disponibles : $extensionCredits'
                : '🔒  Débloque un nouveau thème pour gagner une extension',
            style: TextStyle(
              color: extensionCredits > 0 ? Colors.white : TouchlyColors.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  final String n;
  final String text;
  const _Step({required this.n, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Numéros aux couleurs des cartes A / B / C
          Container(
            width: 22, height: 22,
            decoration: touchlySticker(
              color: const {'1': TouchlyColors.cardRed, '2': TouchlyColors.cardBlue}[n] ?? TouchlyColors.cardGreen,
              shape: BoxShape.circle,
              borderWidth: 1.8,
              depth: 1.5,
            ),
            child: Center(
              child: Text(n,
                  style: const TextStyle(fontFamily: TouchlyFonts.display, color: Colors.white, fontSize: 12.5)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, height: 1.35)),
          ),
        ]),
      );
}

class _BuyPointsCard extends StatelessWidget {
  final String price;
  final VoidCallback onTap;
  const _BuyPointsCard({required this.price, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: touchlySticker(color: TouchlyColors.yellow, radius: 22, depth: 5),
        child: Row(children: [
          Container(
            width: 50, height: 50,
            decoration: touchlyGlass(shape: BoxShape.circle, opacity: 0.28, borderWidth: 2.5, border: TouchlyColors.ink.withOpacity(0.7)),
            child: const Icon(Icons.bolt_rounded, color: TouchlyColors.ink, size: 30),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Pack ${EconomyRules.pointsPackAmount} points',
                  style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.ink, fontSize: 17, fontWeight: FontWeight.w800)),
              SizedBox(height: 2),
              Text('Envie d\'aller plus vite ?',
                  style: TextStyle(color: TouchlyColors.ink, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          ),
          Transform.rotate(
            angle: 0.05,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: touchlyGlass(radius: 12, opacity: 0.28, borderWidth: 2.5, border: TouchlyColors.ink.withOpacity(0.7)),
              child: Text(price,
                  style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 17)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Bannière du thème Spicy (18+), en tête de boutique.
class _SpicyHero extends StatelessWidget {
  final AppTheme theme;
  final bool isNew;
  final UnlockButtonState state;
  final VoidCallback onUnlock;

  const _SpicyHero({
    required this.theme,
    required this.isNew,
    required this.state,
    required this.onUnlock,
  });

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
        child: Stack(children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: RaysPainter(
                base: TouchlyColors.brandRed,
                light: Color(0xFFEE6763),
                dark: TouchlyColors.brandRedDeep,
                center: Offset(0.85, 0.25),
              ),
            ),
          ),
          // Voile sombre en bas : le texte reste lisible sur les rayons.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, TouchlyColors.ink.withOpacity(0.45)],
                ),
              ),
            ),
          ),
          // Grande flamme en filigrane
          Positioned(
            right: -8,
            top: -10,
            child: Transform.rotate(
              angle: 0.35,
              child: Text('🔥', style: TextStyle(fontSize: 100, color: Colors.white.withOpacity(0.9))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Transform.rotate(
                  angle: -0.04,
                  child: StickerBadge(
                    label: isNew ? 'NOUVEAU' : 'À LA UNE',
                    icon: Icons.local_fire_department_rounded,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 8),
                const AdultBadge(),
              ]),
              const SizedBox(height: 12),
              const Text('TOUCHLY',
                  style: TextStyle(fontFamily: TouchlyFonts.display, color: Colors.white, fontSize: 13, letterSpacing: 3, height: 1)),
              Padding(
                padding: const EdgeInsets.only(right: 90),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: StrokeText(
                    theme.name.toUpperCase(),
                    strokeColor: TouchlyColors.ink,
                    strokeWidth: 7,
                    maxLines: 1,
                    textAlign: TextAlign.left,
                    style: const TextStyle(fontFamily: TouchlyFonts.display, color: Colors.white, fontSize: 40, height: 1.1),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 70),
                child: Text(
                  theme.description ?? 'Le quiz le plus chaud de Touchly, entre adultes uniquement.',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                const Expanded(
                  child: Text('Réservé aux adultes · confirmation 18+ au déblocage',
                      maxLines: 2,
                      style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.3)),
                ),
                const SizedBox(width: 10),
                UnlockButton(title: 'Débloquer', price: theme.pointPrice, state: state, onTap: onUnlock),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Carte « Nouveautés » (défilement horizontal en haut de la boutique).
class _NewThemeCard extends StatelessWidget {
  final AppTheme theme;
  final bool isNew;
  final UnlockButtonState state;
  final VoidCallback onUnlock;

  const _NewThemeCard({
    required this.theme,
    required this.isNew,
    required this.state,
    required this.onUnlock,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 158,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: touchlyGlass(radius: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              ThemeThumb(theme: theme, size: 60, radius: 18),
              if (theme.isAdult) const Positioned(right: -6, bottom: -4, child: AdultBadge()),
            ]),
            const Spacer(),
            Transform.rotate(
              angle: 0.08,
              child: isNew
                  ? const StickerBadge(label: 'NEW', icon: Icons.auto_awesome_rounded, fontSize: 11)
                  : const StickerBadge(label: 'RÉCENT', color: TouchlyColors.cardBlue, fontSize: 10),
            ),
          ]),
          const SizedBox(height: 10),
          Expanded(
            child: Text(
              theme.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: TouchlyFonts.card,
                color: TouchlyColors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                height: 1.15,
                shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 1.5))],
              ),
            ),
          ),
          UnlockButton(title: 'Débloquer', price: theme.pointPrice, state: state, onTap: onUnlock, expanded: true),
        ]),
      ),
    );
  }
}

class _LockedThemeCard extends StatelessWidget {
  final AppTheme theme;
  final int balance;
  final UnlockButtonState state;
  final VoidCallback onUnlock;

  const _LockedThemeCard({
    required this.theme,
    required this.balance,
    required this.state,
    required this.onUnlock,
  });

  @override
  Widget build(BuildContext context) {
    final missing = theme.pointPrice - balance;
    final adult = theme.isAdult;
    return Container(
      decoration: adult
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(colors: [SpicyStyle.accent.withOpacity(0.22), Colors.white.withOpacity(0.03)]),
              border: Border.all(color: SpicyStyle.accent.withOpacity(0.55)),
            )
          : null,
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        radius: 22,
        child: Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            ThemeThumb(theme: theme, size: 58, radius: 18),
            Positioned(
              right: -4, bottom: -4,
              child: Container(
                width: 22, height: 22,
                decoration: touchlySticker(
                    color: TouchlyColors.ink, border: Colors.white, shape: BoxShape.circle, borderWidth: 2, depth: 1.5),
                child: const Icon(Icons.lock_rounded, size: 12, color: TouchlyColors.white),
              ),
            ),
          ]),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(theme.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                ),
                if (adult) ...[const SizedBox(width: 6), const AdultBadge()],
              ]),
              if (theme.description != null) ...[
                const SizedBox(height: 2),
                Text(theme.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, height: 1.3)),
              ],
              const SizedBox(height: 5),
              if (adult)
                const Text('Réservé aux adultes – 18+ · texte uniquement',
                    style: TextStyle(color: SpicyStyle.accent, fontSize: 11, fontWeight: FontWeight.w800))
              else if (state == UnlockButtonState.insufficient)
                Text('Il te manque $missing pts',
                    style: const TextStyle(color: TouchlyColors.error, fontSize: 12, fontWeight: FontWeight.w700))
              else
                const Text('Prêt à débloquer',
                    style: TextStyle(color: TouchlyColors.cardGreen, fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 8),
          UnlockButton(title: 'Débloquer', price: theme.pointPrice, state: state, onTap: onUnlock),
        ]),
      ),
    );
  }
}

class _OwnedThemeCard extends StatelessWidget {
  final AppTheme theme;
  final ThemeProgress progress;
  final int balance;
  final UnlockButtonState state;
  final bool justUnlocked;
  final VoidCallback onExtend;

  const _OwnedThemeCard({
    super.key,
    required this.theme,
    required this.progress,
    required this.balance,
    required this.state,
    required this.justUnlocked,
    required this.onExtend,
  });

  @override
  Widget build(BuildContext context) {
    final accent = theme.accentColor ?? TouchlyColors.accentFor(theme.name);
    final String status;
    final Color statusColor;
    if (progress.isComplete) {
      status = 'Toutes les questions sont débloquées';
      statusColor = TouchlyColors.success;
    } else if (state == UnlockButtonState.locked) {
      status = 'Débloque un nouveau thème pour ajouter des questions';
      statusColor = TouchlyColors.textSub;
    } else if (state == UnlockButtonState.insufficient) {
      status = 'Il te manque ${EconomyRules.extensionCost - balance} pts pour +${progress.nextExtensionGain} questions';
      statusColor = TouchlyColors.warn;
    } else {
      status = progress.isStarter ? 'Thème offert' : 'Débloqué';
      statusColor = progress.isStarter ? TouchlyColors.success : TouchlyColors.textSub;
    }

    final card = GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      radius: 22,
      borderColor: justUnlocked ? TouchlyColors.yellow.withOpacity(0.8) : null,
      child: Column(children: [
        Row(children: [
          ThemeThumb(theme: theme, size: 46, radius: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(theme.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
                ),
                if (theme.isAdult) ...[const SizedBox(width: 6), const AdultBadge()],
                if (justUnlocked) ...[
                  const SizedBox(width: 6),
                  const Text('✨', style: TextStyle(fontSize: 13)),
                ],
              ]),
              const SizedBox(height: 2),
              Text(status,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: statusColor, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 8),
          UnlockButton(
            title: '+${progress.nextExtensionGain} questions',
            price: EconomyRules.extensionCost,
            state: state,
            ownedLabel: 'Complet',
            onTap: onExtend,
          ),
        ]),
        const SizedBox(height: 12),
        QuestionsProgressBar(progress: progress, accent: accent),
      ]),
    );

    if (!justUnlocked) return card;
    // Petite célébration : la carte "rebondit" à son arrivée.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.92, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
      child: card,
    );
  }
}

class _InfoLine extends StatelessWidget {
  final String text;
  const _InfoLine({required this.text});

  @override
  Widget build(BuildContext context) => GlassCard(
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13, fontWeight: FontWeight.w700)),
      );
}
