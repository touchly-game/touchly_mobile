import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/notifications/notification_service.dart';
import 'package:touchly/core/notifications/notification_widgets.dart';
import 'package:touchly/core/notifications/reminder_planner.dart';
import 'package:touchly/core/services/demo_theme_memory.dart';
import 'package:touchly/core/services/new_themes_tracker.dart';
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
import 'package:touchly/features/economy/adult_content_gate.dart';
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
import 'package:touchly/features/store/pages/theme_store_page.dart';
import 'package:touchly/features/account/account_sheet.dart';
import 'package:touchly/core/config/app_links.dart';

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
  List<AppTheme> _newThemes = [];
  bool _announcing = false;
  AppTheme? _demoTheme;
  Wallet _wallet = Wallet.empty;
  bool _loading = true;
  String _firstName = '';
  String _lastName = '';
  String _packPrice = EconomyRules.pointsPackFallbackPrice;

  @override
  void initState() {
    super.initState();
    NotificationService.instance.pendingRoute.addListener(_onNotificationRoute);
    _bootstrap();
    PointsPurchaseService.instance.loadProduct().then((_) {
      if (mounted) setState(() => _packPrice = PointsPurchaseService.instance.displayPrice);
    });
  }

  @override
  void dispose() {
    NotificationService.instance.pendingRoute.removeListener(_onNotificationRoute);
    super.dispose();
  }

  /// Premier chargement : offre le pack de départ (3 thèmes) puis charge tout.
  Future<void> _bootstrap() async {
    final demoThemeId = widget.demoThemeId ?? await DemoThemeMemory.read();
    await _repo.grantStarterPack(demoThemeId: demoThemeId);
    await _refreshAll(demoThemeId: demoThemeId);
    // Appli ouverte en touchant une notification : on va au bon écran.
    _onNotificationRoute();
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
    await _checkBoxRewards();
    await _checkNewThemes();
    await _updateReminders();
    if (mounted) await maybeOfferNotifications(context);
  }

  // ── Notifications ──────────────────────────────
  /// Donne aux rappels ce que l'appli sait du joueur (prénom, championnat…).
  Future<void> _updateReminders() async {
    ReminderChampionship? champ;
    final c = _activeChampionship;
    if (c != null) {
      final standings = c.standings;
      final leader = c.roundsPlayed > 0 && standings.isNotEmpty ? standings.first : null;
      champ = ReminderChampionship(
        id: c.id,
        name: c.name,
        emoji: c.emoji,
        nextRound: c.nextRoundNumber,
        leaderName: leader?.player.name,
        leaderPoints: leader?.points ?? 0,
        nextMultiplierTenths: c.nextMultiplierTenths,
      );
    }
    // Le thème le moins cher que ses points permettent de débloquer (jamais un thème 18+).
    AppTheme? affordable;
    for (final t in _latestThemes) {
      if (t.isAdult || _progress.containsKey(t.id) || t.pointPrice <= 0 || t.pointPrice > _wallet.balance) continue;
      if (affordable == null || t.pointPrice < affordable.pointPrice) affordable = t;
    }
    await NotificationService.instance.updateContext(ReminderContext(
      firstName: _firstName,
      championship: champ,
      pointsBalance: _wallet.balance,
      affordableThemeName: affordable?.name,
      affordableThemeEmoji: affordable?.emoji,
    ));
  }

  /// Clic sur une notification : ouvre l'écran prévu (seulement depuis
  /// l'accueil, pour ne jamais interrompre une partie en cours).
  void _onNotificationRoute() {
    final route = NotificationService.instance.pendingRoute.value;
    if (route == null || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    NotificationService.instance.pendingRoute.value = null;
    if (route == 'store') {
      _openThemeStore();
    } else if (route.startsWith('championship:')) {
      final id = route.substring('championship:'.length);
      if (id.isNotEmpty) _openChampionshipRoute(ChampionshipPage(championshipId: id));
    }
  }

  // ── Bonus du code de la boîte (activé sur touchly.shop avec cet e-mail) ──
  bool _claimingRewards = false;
  Future<void> _checkBoxRewards() async {
    if (_claimingRewards) return;
    _claimingRewards = true;
    try {
      final res = await _db.rpc('claim_box_rewards');
      if (res is! List || res.isEmpty || !mounted) return;
      var points = 0;
      var vip = false;
      for (final r in res) {
        if (r is Map) {
          points += (r['points'] as num?)?.toInt() ?? 0;
          if (r['kind'] == 'vip') vip = true;
        }
      }
      await _loadWallet();
      if (!mounted || points <= 0 || ModalRoute.of(context)?.isCurrent != true) return;
      await showBoxRewardPopup(context, points: points, vip: vip);
    } catch (e) {
      debugPrint('Bonus boîte : $e');
    } finally {
      _claimingRewards = false;
    }
  }

  // ── Nouveaux thèmes (pastille boutique + fenêtre « Nouveau ») ──
  Future<void> _checkNewThemes() async {
    final fresh = await NewThemesTracker.instance.unseen(_latestThemes, _progress.keys.toSet());
    if (!mounted) return;
    setState(() => _newThemes = fresh);
    if (fresh.isEmpty || _announcing) return;
    final pending = await NewThemesTracker.instance.toAnnounce(fresh);
    // Pas par-dessus une autre fenêtre (demande d'avis, compte…).
    if (pending.isEmpty || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _announcing = true;
    await NewThemesTracker.instance.markAnnounced(pending.map((t) => t.id));
    if (!mounted) return;
    final go = await showNewThemesPopup(context, pending);
    _announcing = false;
    if (go && mounted) _openThemeStore();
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
      if (mounted) setState(() => _latestThemes = themes);
    } catch (e) {
      debugPrint('Error loading latest themes: $e');
    }
  }

  int get _availableQuestions =>
      _progress.values.fold(0, (sum, p) => sum + p.availableQuestions);

  // ── Navigation ─────────────────────────────────
  Future<void> _logout() async {
    await _db.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  Future<void> _startGame(AppTheme theme, {int startQuestionIndex = 0}) async {
    // Thème 18+ : déclaration de majorité avant le premier accès.
    if (theme.isAdult && !await AdultContentGate.ensure(context, theme: theme)) return;
    if (!mounted) return;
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

  /// Spicy (18+) à l'honneur dans le bloc Boutique tant qu'il n'est pas débloqué.
  AppTheme? get _spicySpotlight {
    for (final t in _latestThemes) {
      if (t.isAdult && !_progress.containsKey(t.id)) return t;
    }
    return null;
  }

  /// Derniers thèmes sortis que le joueur ne possède pas (aperçu boutique).
  List<AppTheme> get _storePreview {
    final owned = _progress.keys.toSet();
    return _latestThemes.where((t) => !owned.contains(t.id)).take(4).toList();
  }

  void _openPoints() {
    showPointsSheet(
      context,
      balance: _wallet.balance,
      themeCount: _ownedThemes.length,
      questionCount: _availableQuestions,
      extensionCredits: _wallet.extensionCredits,
      packPrice: _packPrice,
      onBuyPoints: _buyPoints,
      onOpenStore: _openThemeStore,
    );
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

  // Jeu physique : page du site (liste d'attente / achat). Un bouton
  // « bientôt disponible » serait refusé par l'App Store (règle 2.1).
  void _openGiftPhysicalGame() => AppLinks.open(context, AppLinks.physicalGame);

  void _showAccountDialog() {
    final name = [_firstName, _lastName].where((s) => s.isNotEmpty).join(' ');
    final initials = [
      if (_firstName.isNotEmpty) _firstName[0],
      if (_lastName.isNotEmpty) _lastName[0],
    ].join().toUpperCase();
    showAccountSheet(
      context,
      displayName: name,
      email: _db.auth.currentUser?.email,
      initials: initials,
      onLogout: _logout,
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

    final active = _activeChampionship;

    return Scaffold(
      backgroundColor: TouchlyColors.bgDeep,
      body: TouchlyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            // En-tête fixe : le solde et la boutique restent toujours visibles.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: TouchlyBreakpoints.content),
                  child: HomeTopBar(
                    balance: _wallet.balance,
                    newThemes: _newThemes.length,
                    initials: initials,
                    displayName: displayName,
                    onPoints: _openPoints,
                    onStore: _openThemeStore,
                    onAvatarTap: _showAccountDialog,
                  ),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: TouchlyColors.navy,
                backgroundColor: TouchlyColors.yellow,
                onRefresh: _refreshAll,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 32 + MediaQuery.paddingOf(context).bottom),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: TouchlyBreakpoints.content),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          reveal(HomeGreeting(firstName: _firstName)),
                          const SizedBox(height: 14),

                          // 1. Dernier thème débloqué (ou reprise de la démo)
                          reveal(hero),
                          const SizedBox(height: 26),

                          // 2. Mes thèmes, en grille de 2 colonnes
                          reveal(SectionHeader(
                            title: 'Mes thèmes',
                            count: _loading ? null : _ownedThemes.length,
                            trailingLabel: 'Boutique',
                            onTrailing: _openThemeStore,
                          )),
                          const SizedBox(height: 12),
                          if (_loading)
                            const ThemesLoading()
                          else if (_ownedThemes.isEmpty)
                            EmptyThemesCard(onDiscover: _openThemeStore)
                          else
                            reveal(ThemeGrid(
                              themes: _ownedThemes,
                              progress: _progress,
                              onPlay: _startGame,
                              onStore: _openThemeStore,
                            )),
                          const SizedBox(height: 22),

                          // 3. Touchly Mix
                          reveal(TouchlyMixCard(themes: _ownedThemes, onTap: _openMix)),
                          const SizedBox(height: 16),

                          // 4. Championnat : un seul bloc
                          reveal(ChampionshipHomeCard(
                            active: active,
                            count: _championships.length,
                            onResume: () {
                              if (active != null) {
                                _openChampionshipRoute(ChampionshipLaunchPage(championshipId: active.id));
                              }
                            },
                            onOpen: () {
                              if (active != null) {
                                _openChampionshipRoute(ChampionshipPage(championshipId: active.id));
                              }
                            },
                            onSeeAll: () => _openChampionshipRoute(const ChampionshipListPage()),
                            onCreate: () => _openChampionshipRoute(const ChampionshipCreatePage()),
                          )),
                          const SizedBox(height: 16),

                          // 5. Boutique, mise en avant
                          reveal(StoreHomeCard(
                            preview: _storePreview,
                            newCount: _newThemes.length,
                            spotlight: _spicySpotlight,
                            onTap: _openThemeStore,
                          )),
                          const SizedBox(height: 16),

                          // 6. Modes de jeu
                          reveal(ExploreCard(
                            title: 'Modes de jeu',
                            subtitle: 'Dont le mode Apéro 🍻',
                            icon: Icons.casino_rounded,
                            color: TouchlyColors.yellow,
                            onTap: _openGameModes,
                          )),
                          const SizedBox(height: 16),

                          // 7. Offrir Touchly
                          reveal(PhysicalGameCard(onGift: _openGiftPhysicalGame)),
                        ],
                      ),
                    ),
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
