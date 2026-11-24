import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/services/demo_theme_memory.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/auth/pages/login_page.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/pages/championship_create_page.dart';
import 'package:touchly/features/championship/pages/championship_launch_page.dart';
import 'package:touchly/features/championship/pages/championship_list_page.dart';
import 'package:touchly/features/championship/pages/championship_page.dart';
import 'package:touchly/features/championship/widgets/championship_widgets.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/data/points_purchase_service.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';
import 'package:touchly/features/economy/models/wallet.dart';
import 'package:touchly/features/economy/widgets/buy_points_sheet.dart';
import 'package:touchly/features/game/pages/player_setup_page.dart';
import 'package:touchly/features/game_modes/pages/game_modes_page.dart';
import 'package:touchly/features/home/widgets/home_widgets.dart';
import 'package:touchly/features/mix/pages/touchly_mix_page.dart';
import 'package:touchly/features/mix/widgets/mix_widgets.dart';
import 'package:touchly/features/review/review_request_dialog.dart';
import 'package:touchly/features/store/pages/theme_store_page.dart';

/// Nombre de questions jouées pendant la démo (= index de reprise).
const _demoQuestionsPlayed = 3;

// ─────────────────────────────────────────────
//  GameHomePage — dashboard du joueur connecté
// ─────────────────────────────────────────────
class GameHomePage extends StatefulWidget {
  /// Thème joué pendant la démo. Si non fourni, on lit DemoThemeMemory.
  final String? demoThemeId;

  const GameHomePage({super.key, this.demoThemeId});

  @override
  State<GameHomePage> createState() => _GameHomePageState();
}

class _GameHomePageState extends State<GameHomePage> {
  final _repo = EconomyRepository.instance;
  SupabaseClient get _db => Supabase.instance.client;

  List<AppTheme> _ownedThemes = [];
  List<Championship> _championships = [];
  Map<String, ThemeProgress> _progress = {};
  List<AppTheme> _latestThemes = [];
  AppTheme? _demoTheme;
  Wallet _wallet = Wallet.empty;
  bool _loading = true;
  String _firstName = '';
  String _lastName = '';
  String _packPrice = EconomyRules.pointsPackFallbackPrice;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    ReviewRequestService.maybeShow(context);
    PointsPurchaseService.instance.loadProduct().then((_) {
      if (mounted) setState(() => _packPrice = PointsPurchaseService.instance.displayPrice);
    });
  }

  /// Premier chargement : offre le pack de départ (3 thèmes) puis charge tout.
  Future<void> _bootstrap() async {
    final demoThemeId = widget.demoThemeId ?? await DemoThemeMemory.read();
    await _repo.grantStarterPack(demoThemeId: demoThemeId);
    await _refreshAll(demoThemeId: demoThemeId);
  }

  Future<void> _refreshAll({String? demoThemeId}) async {
    // Après la reprise, DemoThemeMemory est vidée : la carte disparaît.
    final demoId = demoThemeId ?? await DemoThemeMemory.read();
    await Future.wait([
      _loadUserProfile(),
      _loadWallet(),
      _loadThemes(demoId),
      _loadLatestThemes(),
      _loadChampionships(),
    ]);
  }

  // ── Championnats ──────────────────────────────
  /// Renvoie au passage les manches restées sur le téléphone (hors-ligne).
  Future<void> _loadChampionships() async {
    try {
      final list = await ChampionshipRepository.instance.fetchChampionships();
      if (mounted) setState(() => _championships = list);
    } catch (e) {
      debugPrint('Error loading championships: $e');
    }
  }

  Championship? get _activeChampionship {
    for (final c in _championships) {
      if (c.isActive) return c;
    }
    return null;
  }

  Future<void> _openChampionshipRoute(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) _loadChampionships();
  }

  // ── Profil ────────────────────────────────────
  Future<void> _loadUserProfile() async {
    final user = _db.auth.currentUser;
    if (user == null) return;
    try {
      final data = await _db
          .from('app_users')
          .select('first_name, last_name')
          .eq('id', user.id)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _firstName = (data?['first_name'] as String?)?.trim() ?? user.email?.split('@').first ?? '';
        _lastName = (data?['last_name'] as String?)?.trim() ?? '';
      });
    } catch (e) {
      debugPrint('Error loading profile: $e');
    }
  }

  Future<void> _loadWallet() async {
    final wallet = await _repo.fetchWallet();
    if (mounted) setState(() => _wallet = wallet);
  }

  // ── Thèmes possédés + avancement des questions ─
  Future<void> _loadThemes(String? demoThemeId) async {
    if (mounted && _ownedThemes.isEmpty) setState(() => _loading = true);
    try {
      final progress = await _repo.fetchThemeProgress();
      final themes = await _repo.fetchThemesByIds(progress.keys.toList());
      // Les plus récemment débloqués en premier (puis ordre alphabétique).
      themes.sort((a, b) {
        final da = progress[a.id]?.unlockedAt;
        final db = progress[b.id]?.unlockedAt;
        if (da != null && db != null && da != db) return db.compareTo(da);
        return a.name.compareTo(b.name);
      });
      if (!mounted) return;
      setState(() {
        _progress = progress;
        _ownedThemes = themes;
        _demoTheme = null;
        if (demoThemeId != null) {
          for (final t in themes) {
            if (t.id == demoThemeId) _demoTheme = t;
          }
        }
      });
    } catch (e) {
      debugPrint('Error loading themes: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadLatestThemes() async {
    try {
      final themes = await _repo.fetchActiveThemes();
      if (mounted) setState(() => _latestThemes = themes.take(8).toList());
    } catch (e) {
      debugPrint('Error loading latest themes: $e');
    }
  }

  int get _availableQuestions =>
      _progress.values.fold(0, (sum, p) => sum + p.availableQuestions);

  /// Nouveautés = thèmes récents pas encore débloqués.
  List<NewsItem> get _newsItems {
    final owned = _progress.keys.toSet();
    final fresh = _latestThemes.where((t) => !owned.contains(t.id)).take(3).toList();
    return [
      for (var i = 0; i < fresh.length; i++)
        NewsItem(
          tag: i == 0 ? '✨ NOUVEAU' : 'À DÉCOUVRIR',
          title: fresh[i].name,
          subtitle: 'Débloque-le pour ${fresh[i].pointPrice} pts',
          emoji: fresh[i].emoji,
          imageUrl: fresh[i].imageUrl,
          accent: i == 0 ? TouchlyColors.yellow : TouchlyColors.accentFor(fresh[i].name),
          onTap: _openThemeStore,
        ),
    ];
  }

  // ── Navigation ─────────────────────────────────
  Future<void> _logout() async {
    ReviewRequestService.resetSession();
    await _db.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  Future<void> _startGame(AppTheme theme, {int startQuestionIndex = 0}) async {
    if (startQuestionIndex > 0) {
      // La reprise de démo ne se propose qu'une fois.
      await DemoThemeMemory.clear();
      if (mounted) setState(() => _demoTheme = null);
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerSetupPage(theme: theme, catchUpRounds: startQuestionIndex),
      ),
    );
    if (mounted) _refreshAll();
  }

  Future<void> _openMix() async {
    await openTouchlyMix(context);
    if (mounted) _refreshAll();
  }

  Future<void> _openThemeStore() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ThemeStorePage()),
    );
    if (mounted) _refreshAll();
  }

  Future<void> _buyPoints() async {
    final balance = await showBuyPointsSheet(context);
    if (balance != null && mounted) {
      showTouchlySnack(context, '+${EconomyRules.pointsPackAmount} pts ajoutés !');
      _loadWallet();
    }
  }

  void _openGameModes() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const GameModesPage()));
  }

  void _openGiftPhysicalGame() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Boutique physique bientôt disponible !')),
    );
  }

  void _showAccountDialog() {
    final name = [_firstName, _lastName].where((s) => s.isNotEmpty).join(' ');
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: TouchlyColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(name.isNotEmpty ? name : 'Mon compte',
            style: const TextStyle(color: TouchlyColors.white, fontWeight: FontWeight.w800)),
        content: const Text('Tu veux te déconnecter ?', style: TextStyle(color: TouchlyColors.textSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler', style: TextStyle(color: TouchlyColors.textSub)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _logout();
            },
            child: const Text('Se déconnecter',
                style: TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  BUILD
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final displayName = [_firstName, _lastName].where((s) => s.isNotEmpty).join(' ');
    final initials = [
      if (_firstName.isNotEmpty) _firstName[0],
      if (_lastName.isNotEmpty) _lastName[0],
    ].join().toUpperCase();
    final news = _newsItems;

    // Hero : reprise démo > dernier thème > découverte
    final Widget hero;
    final demo = _demoTheme;
    if (demo != null) {
      final available = _progress[demo.id]?.availableQuestions;
      hero = ResumeHeroCard(
        theme: demo,
        played: _demoQuestionsPlayed,
        total: available == null ? null : math.min(EconomyRules.questionsPerGame, available),
        onResume: () => _startGame(demo, startQuestionIndex: _demoQuestionsPlayed),
      );
    } else if (_ownedThemes.isNotEmpty) {
      final last = _ownedThemes.first;
      hero = PlayLastThemeHeroCard(theme: last, onPlay: () => _startGame(last));
    } else {
      hero = EmptyHeroCard(onStore: _openThemeStore);
    }

    var delay = 0;
    Widget reveal(Widget child) {
      final w = FadeSlideIn(delayMs: delay, child: child);
      delay += 70;
      return w;
    }

    return Scaffold(
      backgroundColor: TouchlyColors.bgDeep,
      body: TouchlyBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: TouchlyColors.navy,
            backgroundColor: TouchlyColors.yellow,
            onRefresh: _refreshAll,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: EdgeInsets.fromLTRB(20, 12, 20, 32 + MediaQuery.paddingOf(context).bottom),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      reveal(HomeHeader(
                        firstName: _firstName,
                        displayName: displayName,
                        initials: initials,
                        onAvatarTap: _showAccountDialog,
                      )),
                      const SizedBox(height: 20),

                      // 1. Action principale
                      reveal(hero),
                      const SizedBox(height: 14),

                      // 1 bis. Touchly Mix
                      reveal(TouchlyMixCard(themes: _ownedThemes, onTap: _openMix)),
                      const SizedBox(height: 14),

                      // 1 ter. Championnat en cours : reprise en un geste
                      if (_activeChampionship != null) ...[
                        reveal(ChampionshipResumeCard(
                          championship: _activeChampionship!,
                          otherCount: _championships.length - 1,
                          onResume: () => _openChampionshipRoute(
                              ChampionshipLaunchPage(championshipId: _activeChampionship!.id)),
                          onOpen: () => _openChampionshipRoute(
                              ChampionshipPage(championshipId: _activeChampionship!.id)),
                          onSeeAll: () => _openChampionshipRoute(const ChampionshipListPage()),
                        )),
                        const SizedBox(height: 14),
                      ],

                      // 2. Points Touchly + stats
                      reveal(PointsCard(
                        balance: _wallet.balance,
                        themeCount: _ownedThemes.length,
                        questionCount: _availableQuestions,
                        extensionCredits: _wallet.extensionCredits,
                        packPrice: _packPrice,
                        onBuyPoints: _buyPoints,
                        onOpenStore: _openThemeStore,
                      )),

                      // 3. Nouveautés
                      if (news.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        reveal(NewsStrip(items: news)),
                      ],
                      const SizedBox(height: 14),

                      // 4. Jeu physique — offrir
                      reveal(PhysicalGameCard(onGift: _openGiftPhysicalGame)),
                      const SizedBox(height: 28),

                      // 5. Mes thèmes
                      reveal(SectionHeader(
                        title: 'Mes thèmes',
                        count: _loading ? null : _ownedThemes.length,
                        trailingLabel: 'Débloquer',
                        onTrailing: _openThemeStore,
                      )),
                      const SizedBox(height: 12),
                      if (_loading)
                        const ThemesLoading()
                      else if (_ownedThemes.isEmpty)
                        EmptyThemesCard(onDiscover: _openThemeStore)
                      else
                        ..._ownedThemes.map((t) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: ThemeTile(
                                theme: t,
                                progress: _progress[t.id],
                                onPlay: () => _startGame(t),
                                onExtend: _openThemeStore,
                              ),
                            )),
                      const SizedBox(height: 22),

                      // 6. Explorer
                      reveal(const SectionHeader(title: 'Explorer')),
                      const SizedBox(height: 12),
                      reveal(ChampionshipExploreCard(
                        count: _championships.length,
                        onCreate: () => _openChampionshipRoute(const ChampionshipCreatePage()),
                        onOpenList: () => _openChampionshipRoute(const ChampionshipListPage()),
                      )),
                      const SizedBox(height: 12),
                      reveal(Row(children: [
                        Expanded(
                          child: ExploreCard(
                            title: 'Thèmes',
                            subtitle: 'Débloque avec tes points',
                            icon: Icons.diamond_rounded,
                            color: TouchlyColors.violet,
                            onTap: _openThemeStore,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ExploreCard(
                            title: 'Modes de jeu',
                            subtitle: 'Dont le mode Apéro 🍻',
                            icon: Icons.casino_rounded,
                            color: TouchlyColors.yellow,
                            onTap: _openGameModes,
                          ),
                        ),
                      ])),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
