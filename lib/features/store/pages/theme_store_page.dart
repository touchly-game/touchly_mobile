import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/data/points_purchase_service.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';
import 'package:touchly/features/economy/models/wallet.dart';
import 'package:touchly/features/economy/widgets/buy_points_sheet.dart';
import 'package:touchly/features/economy/widgets/economy_widgets.dart';
import 'package:touchly/features/economy/widgets/questions_progress_bar.dart';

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
    } catch (e) {
      debugPrint('Store load: $e');
      if (mounted) showTouchlySnack(context, 'Erreur lors du chargement.', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<AppTheme> get _locked => _themes.where((t) => !_progress.containsKey(t.id)).toList();
  List<AppTheme> get _owned => _themes.where((t) => _progress.containsKey(t.id)).toList();

  // ── Actions ─────────────────────────────────────────────

  Future<bool> _confirm(String title, String body, String cta) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TouchlyColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(title,
            style: const TextStyle(color: TouchlyColors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        content: Text(body, style: const TextStyle(color: TouchlyColors.textSub, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: TouchlyColors.textSub)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(cta, style: const TextStyle(color: TouchlyColors.yellow, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _unlockTheme(AppTheme theme) async {
    if (_wallet.balance < theme.pointPrice) {
      await showUnlockResult(
        context,
        UnlockResult(ok: false, error: UnlockError.insufficientPoints,
            balance: _wallet.balance, price: theme.pointPrice),
        onBuyPoints: _buyPoints,
      );
      return;
    }
    final ok = await _confirm(
      '${theme.emoji}  ${theme.name}',
      'Débloquer ce thème pour ${theme.pointPrice} pts ?\n'
          'Tu auras accès à 50 % de ses questions, et droit à 1 extension de questions.',
      'Débloquer',
    );
    if (!ok || !mounted) return;

    setState(() => _busyId = theme.id);
    HapticFeedback.mediumImpact();
    final result = await _repo.unlockTheme(theme.id);
    if (!mounted) return;
    setState(() => _busyId = null);
    await showUnlockResult(context, result,
        successMessage: '${theme.emoji}  "${theme.name}" débloqué !', onBuyPoints: _buyPoints);
    if (result.ok) _load();
  }

  Future<void> _unlockExtension(AppTheme theme, ThemeProgress progress) async {
    if (_wallet.extensionCredits <= 0) {
      await showNeedThemeDialog(context, onUnlockTheme: _scrollToLocked);
      return;
    }
    if (_wallet.balance < EconomyRules.extensionCost) {
      await showUnlockResult(
        context,
        UnlockResult(ok: false, error: UnlockError.insufficientPoints,
            balance: _wallet.balance, price: EconomyRules.extensionCost),
        onBuyPoints: _buyPoints,
      );
      return;
    }
    final ok = await _confirm(
      '+${progress.nextExtensionGain} questions',
      'Ajouter ${progress.nextExtensionGain} questions à « ${theme.name} » '
          'pour ${EconomyRules.extensionCost} pts ?',
      'Ajouter',
    );
    if (!ok || !mounted) return;

    setState(() => _busyId = theme.id);
    HapticFeedback.mediumImpact();
    final result = await _repo.unlockExtension(theme.id);
    if (!mounted) return;
    setState(() => _busyId = null);
    await showUnlockResult(context, result,
        successMessage: '+${progress.nextExtensionGain} questions dans « ${theme.name} » !',
        onUnlockTheme: _scrollToLocked,
        onBuyPoints: _buyPoints);
    if (result.ok) _load();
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
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(children: [
                const TouchlyBackButton(),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Boutique',
                      style: TextStyle(color: TouchlyColors.white, fontSize: 22, fontWeight: FontWeight.w900)),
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
                                    busy: _busyId == t.id,
                                    onUnlock: () => _unlockTheme(t),
                                  ),
                                )),
                          const SizedBox(height: 22),
                          SectionHeader(title: 'Mes thèmes · questions', count: _owned.length),
                          const SizedBox(height: 12),
                          ..._owned.map((t) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _OwnedThemeCard(
                                  theme: t,
                                  progress: _progress[t.id]!,
                                  canExtend: _wallet.extensionCredits > 0,
                                  busy: _busyId == t.id,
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
            style: TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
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
          decoration: BoxDecoration(
            color: (extensionCredits > 0 ? TouchlyColors.success : TouchlyColors.warn).withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            extensionCredits > 0
                ? '🎁  Extensions disponibles : $extensionCredits'
                : '🔒  Débloque un nouveau thème pour gagner une extension',
            style: TextStyle(
              color: extensionCredits > 0 ? TouchlyColors.success : TouchlyColors.warn,
              fontSize: 12,
              fontWeight: FontWeight.w800,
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
          Container(
            width: 20, height: 20,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: TouchlyColors.yellow),
            child: Center(
              child: Text(n,
                  style: const TextStyle(color: TouchlyColors.navy, fontSize: 11, fontWeight: FontWeight.w900)),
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
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(colors: [
            TouchlyColors.yellow.withOpacity(0.22),
            TouchlyColors.yellowDeep.withOpacity(0.08),
          ]),
          border: Border.all(color: TouchlyColors.yellow.withOpacity(0.5), width: 1.3),
        ),
        child: Row(children: [
          Container(
            width: 48, height: 48,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: TouchlyColors.primaryButtonGradient),
            child: const Icon(Icons.bolt_rounded, color: TouchlyColors.navy, size: 28),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Pack ${EconomyRules.pointsPackAmount} points',
                  style: TextStyle(color: TouchlyColors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
              SizedBox(height: 2),
              Text('Envie d\'aller plus vite ?',
                  style: TextStyle(color: TouchlyColors.textSub, fontSize: 12)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              gradient: TouchlyColors.primaryButtonGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(price,
                style: const TextStyle(color: TouchlyColors.navy, fontSize: 14, fontWeight: FontWeight.w900)),
          ),
        ]),
      ),
    );
  }
}

class _LockedThemeCard extends StatelessWidget {
  final AppTheme theme;
  final int balance;
  final bool busy;
  final VoidCallback onUnlock;

  const _LockedThemeCard({
    required this.theme,
    required this.balance,
    required this.busy,
    required this.onUnlock,
  });

  @override
  Widget build(BuildContext context) {
    final affordable = balance >= theme.pointPrice;
    final missing = theme.pointPrice - balance;
    return GlassCard(
      padding: const EdgeInsets.all(12),
      radius: 22,
      child: Row(children: [
        Stack(clipBehavior: Clip.none, children: [
          ThemeThumb(theme: theme, size: 58, radius: 18),
          Positioned(
            right: -4, bottom: -4,
            child: Container(
              width: 22, height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TouchlyColors.sheet,
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: const Icon(Icons.lock_rounded, size: 12, color: TouchlyColors.textSub),
            ),
          ),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(theme.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
            if (theme.description != null) ...[
              const SizedBox(height: 2),
              Text(theme.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, height: 1.3)),
            ],
            if (!affordable) ...[
              const SizedBox(height: 4),
              Text('Il te manque $missing pts',
                  style: const TextStyle(color: TouchlyColors.warn, fontSize: 11, fontWeight: FontWeight.w800)),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        _PriceButton(
          label: '${theme.pointPrice} pts',
          enabled: affordable,
          busy: busy,
          onTap: onUnlock,
        ),
      ]),
    );
  }
}

class _OwnedThemeCard extends StatelessWidget {
  final AppTheme theme;
  final ThemeProgress progress;
  final bool canExtend;
  final bool busy;
  final VoidCallback onExtend;

  const _OwnedThemeCard({
    required this.theme,
    required this.progress,
    required this.canExtend,
    required this.busy,
    required this.onExtend,
  });

  @override
  Widget build(BuildContext context) {
    final accent = theme.accentColor ?? TouchlyColors.accentFor(theme.name);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      radius: 22,
      child: Column(children: [
        Row(children: [
          ThemeThumb(theme: theme, size: 46, radius: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(theme.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(
                progress.isStarter ? 'Thème offert' : 'Débloqué',
                style: TextStyle(
                    color: progress.isStarter ? TouchlyColors.success : TouchlyColors.textSub,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          if (progress.isComplete)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Icon(Icons.verified_rounded, color: TouchlyColors.success, size: 26),
            )
          else
            _PriceButton(
              label: '+${progress.nextExtensionGain} · ${EconomyRules.extensionCost} pts',
              enabled: canExtend,
              busy: busy,
              icon: canExtend ? Icons.add_rounded : Icons.lock_rounded,
              onTap: onExtend,
            ),
        ]),
        const SizedBox(height: 12),
        QuestionsProgressBar(progress: progress, accent: accent),
      ]),
    );
  }
}

class _PriceButton extends StatelessWidget {
  final String label;
  final bool enabled;
  final bool busy;
  final IconData icon;
  final VoidCallback onTap;

  const _PriceButton({
    required this.label,
    required this.enabled,
    required this.busy,
    required this.onTap,
    this.icon = Icons.bolt_rounded,
  });

  @override
  Widget build(BuildContext context) {
    // Toujours cliquable : si désactivé, on explique pourquoi.
    return Pressable(
      onTap: busy ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          gradient: enabled ? TouchlyColors.primaryButtonGradient : null,
          color: enabled ? null : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(12),
          border: enabled ? null : Border.all(color: Colors.white.withOpacity(0.12)),
        ),
        child: busy
            ? const SizedBox(
                width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: TouchlyColors.navy),
              )
            : Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 15, color: enabled ? TouchlyColors.navy : TouchlyColors.textSub),
                const SizedBox(width: 4),
                Text(label,
                    style: TextStyle(
                        color: enabled ? TouchlyColors.navy : TouchlyColors.textSub,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900)),
              ]),
      ),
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
