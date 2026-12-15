import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/adult_content_gate.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';
import 'package:touchly/features/economy/models/wallet.dart';
import 'package:touchly/features/economy/unlock_flow.dart';
import 'package:touchly/features/game/controllers/game_session_controller.dart';
import 'package:touchly/features/game/models/game_end_info.dart';
import 'package:touchly/features/game/pages/game_play_page.dart';
import 'package:touchly/features/game/pages/player_setup_page.dart';
import 'package:touchly/features/mix/data/mix_game_builder.dart';
import 'package:touchly/features/mix/widgets/mix_widgets.dart';
import 'package:touchly/features/store/pages/theme_store_page.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

/// Thème "d'affichage" de Touchly Mix (en-têtes, fin de partie).
AppTheme mixDisplayTheme({String id = 'touchly-mix'}) =>
    AppTheme(id: id, name: 'Touchly Mix', emoji: '🔀', accentColor: TouchlyColors.yellow);

/// Point d'entrée Touchly Mix : saisie des joueurs (écran existant),
/// puis choix des thèmes en tour de table.
Future<void> openTouchlyMix(BuildContext context) {
  late final MaterialPageRoute<void> setupRoute;
  setupRoute = MaterialPageRoute<void>(
    builder: (_) => PlayerSetupPage(
      theme: mixDisplayTheme(),
      startLabel: '🎨  Choisir les thèmes',
      nextPageBuilder: (names, aperoMode) => TouchlyMixPage(
        playerNames: names,
        aperoMode: aperoMode,
        setupRoute: setupRoute,
      ),
    ),
  );
  return Navigator.of(context).push<void>(setupRoute);
}

enum _MixStep { pick, handoff, recap, mixing }

/// Touchly Mix : chacun choisit son thème, Touchly mélange les questions,
/// tout le monde joue ensemble avec le moteur de jeu habituel.
class TouchlyMixPage extends StatefulWidget {
  final List<String> playerNames;
  final bool aperoMode;

  /// Choix déjà faits (id de thème par joueur) — utilisé par "Rejouer".
  final List<String?>? initialPickIds;

  /// Écran de saisie des joueurs qui a ouvert cette page : retiré de la
  /// pile au lancement, pour que quitter la partie ramène à l'accueil.
  final Route<void>? setupRoute;

  /// Options transmises au moteur de jeu (ex. : manche de championnat).
  final GameEndBuilder? endExtraBuilder;
  final String? contextBadge;
  final WidgetBuilder? replayBuilder;
  final String? replayLabel;

  const TouchlyMixPage({
    super.key,
    required this.playerNames,
    required this.aperoMode,
    this.initialPickIds,
    this.setupRoute,
    this.endExtraBuilder,
    this.contextBadge,
    this.replayBuilder,
    this.replayLabel,
  });

  @override
  State<TouchlyMixPage> createState() => _TouchlyMixPageState();
}

class _TouchlyMixPageState extends State<TouchlyMixPage> {
  final _repo = EconomyRepository.instance;

  List<AppTheme> _owned = [];
  List<AppTheme> _locked = [];
  Wallet _wallet = Wallet.empty;
  String? _unlockingId;
  Map<String, ThemeProgress> _progress = {};
  bool _loading = true;
  bool _loadError = false;

  late List<String?> _picks;
  int _current = 0;
  _MixStep _step = _MixStep.pick;

  /// Vrai quand on modifie un seul joueur depuis le récapitulatif.
  bool _editingFromRecap = false;

  int get _count => widget.playerNames.length;
  String get _currentName => widget.playerNames[_current];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPickIds;
    _picks = List<String?>.generate(
      _count,
      (i) => initial != null && i < initial.length ? initial[i] : null,
    );
    _load();
  }

  Future<void> _load() async {
    // Premier chargement : l'état initial est déjà "en chargement".
    if (!_loading || _loadError) {
      setState(() {
        _loading = true;
        _loadError = false;
      });
    }
    try {
      final progress = await _repo.fetchThemeProgress();
      final results = await Future.wait([
        _repo.fetchThemesByIds(progress.keys.toList()),
        _repo.fetchActiveThemes(),
        _repo.fetchWallet(),
      ]);
      final owned = (results[0] as List<AppTheme>)..sort((a, b) => a.name.compareTo(b.name));
      final locked = (results[1] as List<AppTheme>).where((t) => !progress.containsKey(t.id)).toList();
      final wallet = results[2] as Wallet;
      if (!mounted) return;

      // On ne garde que les choix encore valides (thème toujours débloqué).
      final ownedIds = owned.map((t) => t.id).toSet();
      final picks = [for (final p in _picks) ownedIds.contains(p) ? p : null];
      final allPicked = picks.every((p) => p != null);
      final somePicked = picks.any((p) => p != null);

      setState(() {
        _progress = progress;
        _owned = owned;
        _locked = locked;
        _wallet = wallet;
        _picks = picks;
        _step = allPicked ? _MixStep.recap : _MixStep.pick;
        _current = allPicked ? 0 : picks.indexWhere((p) => p == null);
        // "Rejouer" avec un thème qui n'est plus disponible : on ne
        // redemande que les choix manquants, puis retour au récap.
        _editingFromRecap = !allPicked && somePicked;
      });
    } catch (e) {
      debugPrint('Touchly Mix — chargement : $e');
      if (mounted) setState(() => _loadError = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  AppTheme? _themeById(String? id) {
    if (id == null) return null;
    for (final t in _owned) {
      if (t.id == id) return t;
    }
    return null;
  }

  int _availableOf(AppTheme t) => _progress[t.id]?.availableQuestions ?? 0;

  // ── Navigation entre les étapes ───────────────────────────

  Future<void> _select(AppTheme theme) async {
    if (_availableOf(theme) == 0) {
      showTouchlySnack(context, 'Ce thème n\'a pas encore de question disponible.', error: true);
      return;
    }
    // Thème 18+ : déclaration de majorité avant le premier accès.
    if (theme.isAdult && !await AdultContentGate.ensure(context, theme: theme)) return;
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _picks[_current] = theme.id);
  }

  // ── Thèmes déblocables avec les points ────────────────────

  /// Thèmes en vente, non possédés, payants et à la portée du solde actuel.
  List<AppTheme> get _unlockable => [
        for (final t in _locked)
          if (t.pointPrice > 0 && t.pointPrice <= _wallet.balance) t,
      ]..sort((a, b) => a.pointPrice != b.pointPrice ? a.pointPrice.compareTo(b.pointPrice) : a.name.compareTo(b.name));

  /// Prix du thème le moins cher encore hors de portée.
  int? get _nextPrice {
    final out = [for (final t in _locked) if (t.pointPrice > _wallet.balance) t.pointPrice]..sort();
    return out.isEmpty ? null : out.first;
  }

  Future<void> _unlockFromMix(AppTheme theme) async {
    final result = await UnlockFlow.unlockTheme(
      context,
      theme,
      balance: _wallet.balance,
      onBusy: (busy) => setState(() => _unlockingId = busy ? theme.id : null),
      onBuyPoints: _openStore,
    );
    if (result?.ok != true || !mounted) return;
    await _load();
    // Le thème tout juste débloqué est choisi pour le joueur en cours.
    if (mounted && _step == _MixStep.pick && _availableOf(theme) > 0) {
      setState(() => _picks[_current] = theme.id);
    }
  }

  void _validate() {
    if (_picks[_current] == null) return;
    HapticFeedback.mediumImpact();
    final missing = _picks.indexWhere((p) => p == null);
    setState(() {
      if (_editingFromRecap) {
        if (missing != -1) {
          _current = missing;
        } else {
          _editingFromRecap = false;
          _step = _MixStep.recap;
        }
      } else if (_current == _count - 1) {
        _step = _MixStep.recap;
      } else {
        _step = _MixStep.handoff;
      }
    });
  }

  void _nextPlayer() {
    HapticFeedback.lightImpact();
    setState(() {
      _current++;
      _step = _MixStep.pick;
    });
  }

  void _editPlayer(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      _current = index;
      _editingFromRecap = true;
      _step = _MixStep.pick;
    });
  }

  void _editAll() {
    HapticFeedback.selectionClick();
    setState(() {
      _current = 0;
      _editingFromRecap = false;
      _step = _MixStep.pick;
    });
  }

  /// Retour arrière : l'étape précédente, sans perdre les choix.
  bool _goBack() {
    switch (_step) {
      case _MixStep.mixing:
        return true;
      case _MixStep.recap:
        setState(() {
          _current = _count - 1;
          _step = _MixStep.pick;
        });
        return true;
      case _MixStep.handoff:
        setState(() => _step = _MixStep.pick);
        return true;
      case _MixStep.pick:
        if (_editingFromRecap) {
          if (_picks.any((p) => p == null)) return false;
          setState(() {
            _editingFromRecap = false;
            _step = _MixStep.recap;
          });
          return true;
        }
        if (_current > 0) {
          setState(() => _current--);
          return true;
        }
        return false; // premier joueur : on quitte l'écran
    }
  }

  void _onBackPressed() {
    if (!_goBack()) Navigator.of(context).maybePop();
  }

  // ── MIX IT ! ──────────────────────────────────────────────

  Future<void> _mixIt() async {
    final picks = [for (final id in _picks) _themeById(id)];
    if (picks.any((t) => t == null)) return;
    HapticFeedback.heavyImpact();
    setState(() => _step = _MixStep.mixing);

    final results = await Future.wait([
      MixGameBuilder.build(picks.cast<AppTheme>()),
      Future<void>.delayed(const Duration(milliseconds: 1700)), // laisse vivre l'animation
    ]);
    final result = results.first as MixResult;
    if (!mounted) return;

    if (result.networkError) {
      setState(() => _step = _MixStep.recap);
      showTouchlySnack(context, 'Connexion impossible. Réessaie dans un instant.', error: true);
      return;
    }

    if (result.questionSet == null || result.needsWarning) {
      final play = await _showStockDialog(result);
      if (!mounted) return;
      if (!play) {
        setState(() => _step = _MixStep.recap);
        return;
      }
    }

    _launch(result);
  }

  /// Mélange court ou thème épuisé : au lieu d'un avertissement, une
  /// invitation à finir la partie pour gagner des points.
  Future<bool> _showStockDialog(MixResult r) async {
    if (r.questionSet == null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ces thèmes sont tout joués ! 🎉',
              style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontWeight: FontWeight.w900, fontSize: 18, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
          content: const Text(
            'Il n\'y a plus de question disponible dans ce mélange. Choisissez d\'autres thèmes, '
            'ou ajoutez des questions dans la boutique.',
            style: TextStyle(color: TouchlyColors.textSub, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK', style: TextStyle(color: TouchlyColors.yellow, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      );
      return false;
    }
    // L'invitation « Et si ta prochaine partie te rapportait… » ne s'affiche
    // qu'une seule fois : ensuite, la partie Mix démarre directement.
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_rewardInviteSeenKey) ?? false) return true;
    if (!mounted) return false;
    await prefs.setBool(_rewardInviteSeenKey, true);
    if (!mounted) return false;
    return showMixRewardInvite(
      context,
      questionCount: r.questionCount,
      balance: _wallet.balance,
      affordableThemes: _unlockable,
      nextPrice: _nextPrice,
    );
  }

  static const _rewardInviteSeenKey = 'touchly_mix_reward_invite_seen';

  void _launch(MixResult result) {
    final set = result.questionSet!;
    final session = GameSessionController()
      ..setPlayers(widget.playerNames, aperoMode: widget.aperoMode);
    final names = widget.playerNames;
    final apero = widget.aperoMode;
    final pickIds = List<String?>.from(_picks);
    final nav = Navigator.of(context);
    final setup = widget.setupRoute;

    nav.pushReplacement(
      MaterialPageRoute(
        builder: (_) => GamePlayPage(
          theme: mixDisplayTheme(id: set.sessionThemeId),
          session: session,
          presetQuestions: set,
          endExtraBuilder: widget.endExtraBuilder,
          contextBadge: widget.contextBadge,
          replayLabel: widget.replayLabel,
          replayBuilder: widget.replayBuilder ??
              (_) => TouchlyMixPage(
                    playerNames: names,
                    aperoMode: apero,
                    initialPickIds: pickIds,
                  ),
        ),
      ),
    );
    // Comme une partie classique : quitter la partie ramène à l'accueil.
    if (setup != null && setup.isActive) nav.removeRoute(setup);
  }

  Future<void> _openStore() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ThemeStorePage()));
    if (mounted) _load();
  }

  // ── UI ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == _MixStep.pick &&
          (_editingFromRecap ? _picks.any((p) => p == null) : _current == 0),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: TouchlyColors.bgDeep,
        body: TouchlyBackground(
          child: SafeArea(
            child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.content,
                child: _loading
                ? const Center(child: CircularProgressIndicator(color: TouchlyColors.yellow, strokeWidth: 2.5))
                : _loadError
                    ? MixMessage(
                        emoji: '📡',
                        title: 'Connexion impossible',
                        subtitle: 'Vérifie ta connexion puis réessaie.',
                        actionLabel: 'Réessayer',
                        onAction: _load,
                      )
                    : _owned.isEmpty
                        ? MixMessage(
                            emoji: '🔒',
                            title: 'Aucun thème débloqué',
                            subtitle: 'Débloque un thème avec tes points pour créer un mix.',
                            actionLabel: 'Voir la boutique',
                            onAction: _openStore,
                          )
                        : AnimatedSwitcher(
                            duration: const Duration(milliseconds: 380),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            layoutBuilder: (current, previous) => Stack(
                              fit: StackFit.expand,
                              children: [...previous, if (current != null) current],
                            ),
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween<Offset>(begin: const Offset(0.08, 0), end: Offset.zero)
                                    .animate(anim),
                                child: child,
                              ),
                            ),
                            child: KeyedSubtree(
                              key: ValueKey('${_step.name}-$_current'),
                              child: _buildStep(),
                            ),
                          ),
              ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case _MixStep.pick:
        return _buildPick();
      case _MixStep.handoff:
        return MixHandoffView(
          previousName: _currentName,
          previousTheme: _themeById(_picks[_current])!,
          nextName: widget.playerNames[_current + 1],
          nextIndex: _current + 1,
          total: _count,
          onReady: _nextPlayer,
          onBack: _goBack,
        );
      case _MixStep.recap:
        return _buildRecap();
      case _MixStep.mixing:
        return MixingView(
          themes: [for (final id in _picks.toSet()) if (_themeById(id) != null) _themeById(id)!],
        );
    }
  }

  Widget _buildPick() {
    final selectedId = _picks[_current];
    final isLast = _current == _count - 1;
    final label = _editingFromRecap
        ? 'Enregistrer mon choix'
        : isLast
            ? 'Voir le mélange'
            : 'Valider mon choix';

    return Column(children: [
      MixHeader(
        stepLabel: 'Joueur ${_current + 1} sur $_count',
        onBack: _onBackPressed,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        child: MixPlayersProgress(
          names: widget.playerNames,
          pickedEmojis: [for (final id in _picks) _themeById(id)?.emoji],
          current: _current,
        ),
      ),
      Expanded(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
              sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(fontFamily: TouchlyFonts.card, 
                          color: TouchlyColors.white, fontSize: 26, fontWeight: FontWeight.w900, height: 1.15, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))]),
                      children: [
                        const TextSpan(text: 'Au tour de '),
                        TextSpan(text: _currentName, style: const TextStyle(color: TouchlyColors.yellow)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text('Quel thème souhaites-tu choisir ?',
                      style: TextStyle(color: TouchlyColors.textSub, fontSize: 14.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.92,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final t = _owned[i];
                    final chosenBy = [
                      for (var p = 0; p < _count; p++)
                        if (p != _current && _picks[p] == t.id) widget.playerNames[p],
                    ];
                    return MixThemeCard(
                      theme: t,
                      availableQuestions: _availableOf(t),
                      selected: selectedId == t.id,
                      chosenBy: chosenBy,
                      onTap: () => _select(t),
                    );
                  },
                  childCount: _owned.length,
                ),
              ),
            ),
            if (_locked.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                  child: MixUnlockableThemes(
                    balance: _wallet.balance,
                    themes: _unlockable,
                    nextPrice: _nextPrice,
                    busyId: _unlockingId,
                    onUnlock: _unlockFromMix,
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: YellowButton(
          label: label,
          icon: _editingFromRecap || isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
          onTap: selectedId == null ? null : _validate,
        ),
      ),
    ]);
  }

  Widget _buildRecap() {
    final themes = [for (final id in _picks) _themeById(id)!];
    final distinct = themes.map((t) => t.id).toSet().length;

    return Column(children: [
      MixHeader(stepLabel: 'Récapitulatif', onBack: _onBackPressed),
      Expanded(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          children: [
            const Text('Votre mélange est prêt !',
                style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 26, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
            const SizedBox(height: 4),
            Text(
              '$_count joueurs · $distinct thème${distinct > 1 ? 's' : ''} · '
              'jusqu\'à ${EconomyRules.questionsPerGame} questions',
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            MixDistributionBar(themes: themes),
            const SizedBox(height: 18),
            for (var i = 0; i < _count; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FadeSlideIn(
                  delayMs: 60 * i,
                  child: MixRecapRow(
                    index: i,
                    name: widget.playerNames[i],
                    theme: themes[i],
                    onEdit: () => _editPlayer(i),
                  ),
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Column(children: [
          MixItButton(onTap: _mixIt),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _editAll,
            icon: const Icon(Icons.edit_rounded, size: 16, color: TouchlyColors.textSub),
            label: const Text('Modifier les choix',
                style: TextStyle(color: TouchlyColors.textSub, fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
    ]);
  }
}
