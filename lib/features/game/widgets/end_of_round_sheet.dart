import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:touchly/features/game/controllers/game_session_controller.dart';
import 'package:touchly/core/theme/touchly_colors.dart';

import 'package:touchly/features/game/models/game_player.dart';
import 'package:touchly/features/game/models/game_table.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/game/widgets/steal_throw_sheet.dart';

/// Ouvre le popup bloquant de fin de manche.
///
/// Les règles (bombes, cartes Chance, voisins) sont appliquées par
/// [GameTable] : cet écran ne propose que les choix réellement possibles.
///
/// ⚠️ Un joueur ne peut recevoir qu'UNE SEULE carte par manche
/// (bonne réponse OU bombe OU chance OU vol de point) — conforme aux
/// règles physiques du jeu : on ne lance sa main qu'une fois et on
/// n'attrape qu'une carte. Les catégories de sélection sont donc
/// mutuellement exclusives ci-dessous : un joueur déjà assigné à une
/// catégorie est automatiquement grisé dans les autres.
///
/// Cartes Chance : une seule devant soi (Chance 🍀 ou Vol de point 🟣).
/// Un joueur qui en a déjà une est grisé dans ces deux catégories.
/// Le Vol de point se joue tout de suite (choix de l'adversaire) ou se
/// garde ; une carte gardée se joue aussi ici à la fin d'une manche.
/// Jouer la carte lance « 3, 2, 1, GO ! » : le voleur lance sa main et on
/// indique s'il a réussi (point volé) ou raté (carte perdue).
///
/// [announce] : voix de l'appli pour le « GO ! ». [liveThrow] = false pour
/// une saisie après coup (rattrapage démo) : pas de décompte, on demande
/// directement si le lancer a réussi.
Future<RoundOutcome?> showEndOfRoundSheet(
    BuildContext context, {
      required GameSessionController controller,
      String? roundLabel,
      ValueChanged<String>? announce,
      bool liveThrow = true,
    }) {
  return showModalBottomSheet<RoundOutcome>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _EndOfRoundSheet(
      controller: controller,
      roundLabel: roundLabel,
      announce: announce,
      liveThrow: liveThrow,
    ),
  );
}

/// Catégorie de carte attribuée à un joueur pour la manche en cours.
/// Sert uniquement à calculer les exclusions croisées entre grilles.
enum _CardCategory { correct, bomb, chance, steal }

class _EndOfRoundSheet extends StatefulWidget {
  final GameSessionController controller;
  final String? roundLabel;
  final ValueChanged<String>? announce;
  final bool liveThrow;
  const _EndOfRoundSheet({
    required this.controller,
    this.roundLabel,
    this.announce,
    this.liveThrow = true,
  });

  @override
  State<_EndOfRoundSheet> createState() => _EndOfRoundSheetState();
}

class _EndOfRoundSheetState extends State<_EndOfRoundSheet> {
  String? _correctPlayerId;
  final Set<String> _bombIds = {}; // ordre de saisie conservé
  final Set<String> _chanceIds = {};

  /// Carte Chance jouée par chaque joueur qui a attrapé une bombe
  /// (absent = il garde la bombe).
  final Map<String, ChanceUse> _chanceUses = {};

  /// Joueurs qui ont attrapé une carte Vol de point cette manche.
  final Set<String> _stealIds = {};

  /// Vol de point joué : voleur → lancer (adversaire + réussi / raté).
  /// Absent = carte gardée pour plus tard.
  final Map<String, PointSteal> _steals = {};

  GameSessionController get _c => widget.controller;

  /// Joueurs pouvant attraper une carte : ni éliminés, ni exclus de la
  /// manche (touche avant le GO). Avec 1 ou 2 bombes, on joue normalement.
  List<GamePlayer> get _selectable => _c.selectablePlayers;

  /// Catégorie actuellement attribuée à chaque joueur (une seule
  /// carte par joueur et par manche).
  Map<String, _CardCategory> get _assignments {
    final map = <String, _CardCategory>{};
    if (_correctPlayerId != null) map[_correctPlayerId!] = _CardCategory.correct;
    for (final id in _bombIds) map[id] = _CardCategory.bomb;
    for (final id in _chanceIds) map[id] = _CardCategory.chance;
    for (final id in _stealIds) map[id] = _CardCategory.steal;
    return map;
  }

  /// Joueurs qui ont déjà une carte Chance devant eux (Chance ou Vol de
  /// point) : ils ne peuvent pas en prendre une autre.
  Set<String> get _chanceHolders => {
        for (final p in _c.players)
          if (p.hasChanceCard) p.id,
      };

  /// Joueurs qui peuvent jouer un Vol de point à la fin de cette manche :
  /// ceux qui viennent d'en attraper un, puis ceux qui en gardaient un.
  List<GamePlayer> get _thieves => [
        for (final id in _stealIds)
          if (_c.playerById(id) != null) _c.playerById(id)!,
        for (final p in _c.players)
          if (p.steals > 0 && !p.isEliminated && !_stealIds.contains(p.id)) p,
      ];

  /// Points d'un joueur une fois la bonne réponse de la manche comptée.
  int _pointsAfterCorrect(GamePlayer p) => p.points + (p.id == _correctPlayerId ? 1 : 0);

  /// Points encore « volables » chez [victim] si [thiefId] le choisit
  /// (les autres vols RÉUSSIS sur lui sont déduits).
  int _stealablePoints(GamePlayer victim, String thiefId) {
    final others = _steals.values.where((s) => s.thiefId != thiefId && s.victimId == victim.id && s.hit).length;
    return _pointsAfterCorrect(victim) - others;
  }

  /// Adversaires que [thiefId] peut voler : en jeu, avec au moins un point
  /// (bonne réponse de la manche comprise).
  List<GamePlayer> _stealTargetsFor(String thiefId) => [
        for (final p in _c.players)
          if (p.id != thiefId && !p.isEliminated && _pointsAfterCorrect(p) > 0) p,
      ];

  /// Bombe transmise : toujours au voisin encore en jeu de ce côté,
  /// même s'il a déjà attrapé une carte ce tour-ci.
  PassOption _passOption(String holderId, TableSide side) => _c.passOption(holderId, side);

  /// Après chaque changement : on oublie la carte Chance d'un joueur qui
  /// n'a plus de bombe dans cette manche.
  void _sanitize() {
    for (final id in [..._chanceUses.keys]) {
      final holder = _c.playerById(id);
      if (!_bombIds.contains(id) || holder == null || holder.chances <= 0) _chanceUses.remove(id);
    }
    // Vol de point : le voleur doit toujours avoir sa carte, et l'adversaire
    // choisi doit encore avoir un point à perdre.
    final thiefIds = {for (final t in _thieves) t.id};
    for (final thief in [..._steals.keys]) {
      final victim = _c.playerById(_steals[thief]!.victimId);
      if (!thiefIds.contains(thief) || victim == null || _stealablePoints(victim, thief) <= 0) {
        _steals.remove(thief);
      }
    }
  }

  /// Retire un joueur de toutes les catégories AUTRES que celle
  /// passée en paramètre — garantit l'exclusivité "1 carte/joueur".
  void _clearOtherCategories(String id, _CardCategory keep) {
    if (keep != _CardCategory.correct && _correctPlayerId == id) _correctPlayerId = null;
    if (keep != _CardCategory.bomb) {
      _bombIds.remove(id);
      _chanceUses.remove(id);
    }
    if (keep != _CardCategory.chance) _chanceIds.remove(id);
    if (keep != _CardCategory.steal) _stealIds.remove(id);
  }

  void _update(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(() {
      change();
      _sanitize();
    });
  }

  void _toggleCorrect(String id) => _update(() {
        if (_correctPlayerId == id) {
          _correctPlayerId = null;
        } else {
          _clearOtherCategories(id, _CardCategory.correct);
          _correctPlayerId = id;
        }
      });

  void _toggleBomb(String id) => _update(() {
        if (!_bombIds.remove(id)) {
          _clearOtherCategories(id, _CardCategory.bomb);
          _bombIds.add(id);
        } else {
          _chanceUses.remove(id);
        }
      });

  void _toggleChance(String id) => _update(() {
        if (!_chanceIds.remove(id)) {
          _clearOtherCategories(id, _CardCategory.chance);
          _chanceIds.add(id);
        }
      });

  void _toggleSteal(String id) => _update(() {
        if (!_stealIds.remove(id)) {
          _clearOtherCategories(id, _CardCategory.steal);
          _stealIds.add(id);
        }
      });

  /// Joue le Vol de point de [thief] contre [victim] : « 3, 2, 1, GO ! »,
  /// lancer, puis réussi ou raté. Annulé = carte gardée.
  Future<void> _playSteal(GamePlayer thief, GamePlayer victim) async {
    final hit = await showStealThrowSheet(
      context,
      thief: thief,
      victim: victim,
      announce: widget.announce,
      countdown: widget.liveThrow,
    );
    if (hit == null || !mounted) return;
    _update(() => _steals[thief.id] = PointSteal(thief.id, victim.id, hit: hit));
  }

  /// Efface le lancer saisi (erreur de saisie) : la carte redevient jouable.
  void _clearSteal(String thiefId) => _update(() => _steals.remove(thiefId));

  void _setChanceUse(String holderId, ChanceUse? use) => _update(() {
        if (use == null) {
          _chanceUses.remove(holderId);
        } else {
          _chanceUses[holderId] = use;
        }
      });

  RoundOutcome get _outcome => RoundOutcome(
        correctPlayerId: _correctPlayerId,
        bombs: [for (final id in _bombIds) BombCatch(id, chance: _chanceUses[id])],
        chanceCatcherIds: _chanceIds.toList(),
        stealCatcherIds: _stealIds.toList(),
        steals: _steals.values.toList(),
      );

  /// Joueurs qui seront éliminés à la validation (3e bombe).
  List<GamePlayer> get _upcomingEliminations {
    final after = GameTable.applyRound(_c.players, _outcome, excludedIds: _c.excludedThisRoundIds);
    return [
      for (final p in after)
        if (p.isEliminated && !(_c.playerById(p.id)?.isEliminated ?? true)) p,
    ];
  }

  void _confirm() {
    HapticFeedback.mediumImpact();
    Navigator.pop(context, _outcome);
  }

  @override
  Widget build(BuildContext context) {
    final excludedPlayers = _c.excludedThisRound;
    final assignments = _assignments;
    final eliminations = _upcomingEliminations;
    final holders = _chanceHolders;
    final thieves = _thieves;
    final reserveThieves = thieves.where((t) => !_stealIds.contains(t.id)).toList();
    // Chance et Vol de point : grisés si déjà une autre carte cette manche,
    // ou si le joueur a déjà une carte Chance devant lui.
    Set<String> lockedFor(_CardCategory cat) => {
          for (final e in assignments.entries)
            if (e.value != cat) e.key,
          ...holders,
        };
    Widget stealRow(GamePlayer thief) {
      final steal = _steals[thief.id];
      return _StealResolutionRow(
        thief: thief,
        caughtNow: _stealIds.contains(thief.id),
        steal: steal,
        victim: steal == null ? null : _c.playerById(steal.victimId),
        targets: [
          for (final p in _stealTargetsFor(thief.id))
            (player: p, points: _pointsAfterCorrect(p), available: _stealablePoints(p, thief.id) > 0),
        ],
        onPlay: (victim) => _playSteal(thief, victim),
        onClear: () => _clearSteal(thief.id),
      );
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Container(
        decoration: touchlySheetDecoration(),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.38),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
              child: Row(
                children: [
                  Text(widget.roundLabel != null ? '🔁' : '🎯', style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Text(widget.roundLabel ?? 'Fin de la manche',
                      style: const TextStyle(fontFamily: TouchlyFonts.card, 
                          color: TouchlyColors.white, fontSize: 19, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '1 carte attrapée par joueur — la sélection dans une catégorie retire le joueur des autres.',
                  style: TextStyle(
                      color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 11.5, height: 1.3),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                children: [
                  // ── Rappel des joueurs exclus (touche anticipée) ──
                  if (excludedPlayers.isNotEmpty) ...[
                    _ExcludedReminderCard(players: excludedPlayers),
                    const SizedBox(height: 18),
                  ],

                  const _SectionLabel(emoji: '✅', label: 'Qui a la bonne réponse ?'),
                  const SizedBox(height: 10),
                  _PlayerChipGrid(
                    allPlayers: _c.players,
                    players: _selectable,
                    selected: {if (_correctPlayerId != null) _correctPlayerId!},
                    disabledIds: assignments.entries
                        .where((e) => e.value != _CardCategory.correct)
                        .map((e) => e.key)
                        .toSet(),
                    accent: TouchlyColors.correct,
                    onTap: _toggleCorrect,
                  ),
                  const SizedBox(height: 22),
                  const _SectionLabel(emoji: '💣', label: 'Qui a chopé une Bombe ?'),
                  const SizedBox(height: 10),
                  _PlayerChipGrid(
                    allPlayers: _c.players,
                    players: _selectable,
                    selected: _bombIds,
                    disabledIds: assignments.entries
                        .where((e) => e.value != _CardCategory.bomb)
                        .map((e) => e.key)
                        .toSet(),
                    accent: TouchlyColors.danger,
                    onTap: _toggleBomb,
                  ),
                  for (final id in _bombIds)
                    _BombResolutionRow(
                      player: _c.playerById(id)!,
                      use: _chanceUses[id],
                      left: _passOption(id, TableSide.left),
                      right: _passOption(id, TableSide.right),
                      onChanged: (use) => _setChanceUse(id, use),
                    ),
                  const SizedBox(height: 22),
                  const _SectionLabel(emoji: '🍀', label: 'Qui a chopé une Chance ?'),
                  const SizedBox(height: 4),
                  Text(
                    'Elle se garde devant soi et se joue plus tard, contre une bombe.',
                    style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  _PlayerChipGrid(
                    allPlayers: _c.players,
                    players: _selectable,
                    selected: _chanceIds,
                    disabledIds: lockedFor(_CardCategory.chance),
                    accent: TouchlyColors.answerB,
                    onTap: _toggleChance,
                  ),
                  const SizedBox(height: 22),
                  const _SectionLabel(emoji: '🟣', label: 'Qui a chopé un Vol de point ?'),
                  const SizedBox(height: 4),
                  Text(
                    'Il tente de voler un point tout de suite (au GO !, il lance sa main), ou garde la carte pour plus tard.',
                    style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  _PlayerChipGrid(
                    allPlayers: _c.players,
                    players: _selectable,
                    selected: _stealIds,
                    disabledIds: lockedFor(_CardCategory.steal),
                    accent: TouchlyColors.cardViolet,
                    onTap: _toggleSteal,
                  ),
                  for (final id in _stealIds)
                    if (_c.playerById(id) != null) stealRow(_c.playerById(id)!),
                  if (holders.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '1 carte Chance maximum devant soi : ceux qui en ont déjà une (🍀 ou 🟣) sont grisés.',
                      style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.7), fontSize: 11),
                    ),
                  ],
                  // ── Cartes Vol de point gardées des manches précédentes ──
                  if (reserveThieves.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    const _SectionLabel(emoji: '🟣', label: 'Vol de point en réserve'),
                    const SizedBox(height: 4),
                    Text(
                      'Ces joueurs gardent une carte Vol de point : ils peuvent la jouer maintenant.',
                      style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 11.5),
                    ),
                    for (final t in reserveThieves) stealRow(t),
                  ],
                  if (eliminations.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    _EliminationReminderCard(players: eliminations),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: StickerButton(
                label: 'Confirmer et continuer',
                icon: Icons.check_rounded,
                onTap: _confirm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Rappel : joueurs exclus de cette manche
// ─────────────────────────────────────────────
class _ExcludedReminderCard extends StatelessWidget {
  final List<GamePlayer> players;
  const _ExcludedReminderCard({required this.players});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: touchlyGlass(radius: 18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Text('🖐️', style: TextStyle(fontSize: 15)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            players.length > 1
                ? 'Exclus de cette manche (touche avant le GO)'
                : 'Exclu de cette manche (touche avant le GO)',
            style: const TextStyle(
                fontFamily: TouchlyFonts.card,
                color: TouchlyColors.error,
                fontSize: 14,
                fontWeight: FontWeight.w800),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      Text(
        '${players.map((p) => p.name).join(', ')} — pas de point, pas de bombe, pas de chance sur cette question. Retour au jeu dès la prochaine.',
        style: const TextStyle(
            color: TouchlyColors.textSub,
            fontSize: 12.5,
            height: 1.4),
      ),
    ]),
  );
}

class _SectionLabel extends StatelessWidget {
  final String emoji, label;
  const _SectionLabel({required this.emoji, required this.label});

  @override
  Widget build(BuildContext context) => Row(children: [
    Text(emoji, style: const TextStyle(fontSize: 17)),
    const SizedBox(width: 8),
    Flexible(
      child: Text(label,
          style: const TextStyle(
              fontFamily: TouchlyFonts.card,
              color: TouchlyColors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
    ),
  ]);
}

class _PlayerChipGrid extends StatelessWidget {
  /// Tous les joueurs de la partie : sert à garder la même couleur
  /// pour un joueur quel que soit le filtre appliqué.
  final List<GamePlayer> allPlayers;
  final List<GamePlayer> players;
  final Set<String> selected;
  final Color accent;
  final ValueChanged<String> onTap;

  /// Joueurs déjà assignés à une AUTRE catégorie pour cette manche.
  /// Ils sont grisés et non cliquables — un joueur ne peut recevoir
  /// qu'une seule carte par manche.
  final Set<String> disabledIds;

  const _PlayerChipGrid({
    required this.allPlayers,
    required this.players,
    required this.selected,
    required this.accent,
    required this.onTap,
    this.disabledIds = const {},
  });

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) {
      return Text('Aucun joueur disponible',
          style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.6), fontSize: 13));
    }
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: players.map((p) {
        final idx = allPlayers.indexWhere((x) => x.id == p.id).clamp(0, 99);
        final isSelected = selected.contains(p.id);
        final isDisabled = disabledIds.contains(p.id);
        final color = TouchlyColors.avatarPalette[idx % TouchlyColors.avatarPalette.length];

        return GestureDetector(
          onTap: isDisabled ? null : () => onTap(p.id),
          child: Opacity(
            opacity: isDisabled ? 0.35 : 1.0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: isSelected
                  ? touchlySticker(color: accent, radius: 16, borderWidth: 3, depth: 1.5)
                  : touchlyGlass(radius: 16, borderWidth: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? Colors.white : color,
                    border: Border.all(color: TouchlyColors.ink, width: 1.5),
                  ),
                  child: Center(
                    child: isSelected
                        ? Icon(Icons.check_rounded, size: 15, color: accent)
                        : isDisabled
                        ? const Icon(Icons.lock_rounded, size: 12, color: Colors.white)
                        : Text(p.name.isNotEmpty ? p.name[0].toUpperCase() : '?',
                        style: TextStyle(
                            fontFamily: TouchlyFonts.display,
                            color: TouchlyColors.onColor(color), fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Text(p.name,
                    style: TextStyle(
                        fontFamily: TouchlyFonts.card,
                        color: isSelected ? TouchlyColors.onColor(accent) : TouchlyColors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800)),
                // Bombes et carte Chance déjà devant le joueur
                if (p.bombs > 0 || p.hasChanceCard) ...[
                  const SizedBox(width: 6),
                  Text(
                    [
                      if (p.bombs > 0) '💣${p.bombs}',
                      if (p.chances > 0) '🍀',
                      if (p.steals > 0) '🟣',
                    ].join(' '),
                    style: const TextStyle(fontSize: 10.5),
                  ),
                ],
              ]),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _BombResolutionRow extends StatelessWidget {
  final GamePlayer player;
  final ChanceUse? use;
  final PassOption left;
  final PassOption right;
  final ValueChanged<ChanceUse?> onChanged;

  const _BombResolutionRow({
    required this.player,
    required this.use,
    required this.left,
    required this.right,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final hasChance = player.chances > 0;
    final bombsAfter = use == null ? player.bombs + 1 : player.bombs;
    // Plus que deux joueurs en jeu : le voisin de gauche est aussi celui de droite.
    final sameNeighbor = left.target != null && left.target?.id == right.target?.id;

    Widget passPill(PassOption opt, ChanceUse value, String arrow, String where) {
      if (!opt.isAvailable) return const SizedBox.shrink();
      final name = opt.target!.name;
      return _ResPill(
        label: '$arrow Transmettre à $name ($where)',
        selected: use == value,
        onTap: () => onChanged(value),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color.lerp(TouchlyColors.surface, TouchlyColors.danger, 0.3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: TouchlyColors.danger, width: 2),
        boxShadow: [BoxShadow(color: Color.lerp(TouchlyColors.danger, TouchlyColors.ink, 0.55)!, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('💣 ${player.name}',
                style: const TextStyle(color: TouchlyColors.white, fontSize: 13, fontWeight: FontWeight.w800)),
          ),
          Text(
            bombsAfter >= 3 ? '💀 3e bombe' : '$bombsAfter/3 bombe${bombsAfter > 1 ? 's' : ''}',
            style: TextStyle(
                color: bombsAfter >= 3 ? TouchlyColors.danger : TouchlyColors.textSub,
                fontSize: 11.5,
                fontWeight: FontWeight.w800),
          ),
        ]),
        const SizedBox(height: 6),
        if (!hasChance)
          Text(
            'Pas de carte Chance en réserve : ${player.name} garde la bombe.',
            style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 11.5),
          )
        else ...[
          Text(
            '🍀 ${player.name} a une carte Chance. La jouer ?',
            style: const TextStyle(color: TouchlyColors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _ResPill(label: 'Garder la bombe', selected: use == null, onTap: () => onChanged(null)),
            _ResPill(
              label: '🛡️ Désamorcer',
              selected: use == ChanceUse.defuse,
              onTap: () => onChanged(ChanceUse.defuse),
            ),
            if (sameNeighbor)
              passPill(right, ChanceUse.passRight, '↔️', 'seul voisin')
            else ...[
              passPill(right, ChanceUse.passRight, '➡️', 'à ma droite'),
              passPill(left, ChanceUse.passLeft, '⬅️', 'à ma gauche'),
            ],
          ]),
        ],
      ]),
    );
  }
}

/// Vol de point : choix de l'adversaire (avec ses points) qui lance le
/// « GO ! », ou carte gardée pour plus tard. Une fois le lancer fait, la
/// ligne affiche le résultat (réussi / raté), modifiable en cas d'erreur.
/// Si personne n'a de point, la carte est gardée.
class _StealResolutionRow extends StatelessWidget {
  final GamePlayer thief;
  final bool caughtNow;

  /// Lancer déjà saisi (null = pas encore joué).
  final PointSteal? steal;
  final GamePlayer? victim;
  final List<({GamePlayer player, int points, bool available})> targets;
  final ValueChanged<GamePlayer> onPlay;
  final VoidCallback onClear;

  const _StealResolutionRow({
    required this.thief,
    required this.caughtNow,
    required this.steal,
    required this.victim,
    required this.targets,
    required this.onPlay,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    const violet = TouchlyColors.cardViolet;
    final played = steal;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color.lerp(TouchlyColors.surface, violet, 0.32),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: violet, width: 2),
        boxShadow: const [BoxShadow(color: TouchlyColors.cardVioletDeep, offset: Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          caughtNow ? '🟣 ${thief.name} a un Vol de point !' : '🟣 ${thief.name} garde un Vol de point',
          style: const TextStyle(color: TouchlyColors.white, fontSize: 13, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        if (played != null)
          _StealResult(thief: thief, victim: victim, hit: played.hit, onClear: onClear)
        else if (targets.isEmpty)
          Text(
            'Personne n\'a encore de point : ${thief.name} garde la carte pour plus tard.',
            style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.85), fontSize: 11.5),
          )
        else ...[
          const Text(
            'À qui voler un point ? Au GO !, il lance sa main.',
            style: TextStyle(color: TouchlyColors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _ResPill(
              label: 'La garder pour plus tard',
              selected: true,
              onTap: () {},
            ),
            for (final t in targets)
              Opacity(
                opacity: t.available ? 1 : 0.4,
                child: _ResPill(
                  label: '${t.player.name} · ⭐ ${t.points} pt${t.points > 1 ? 's' : ''}',
                  selected: false,
                  onTap: t.available ? () => onPlay(t.player) : () {},
                ),
              ),
          ]),
        ],
      ]),
    );
  }
}

/// Résultat d'un Vol de point déjà lancé.
class _StealResult extends StatelessWidget {
  final GamePlayer thief;
  final GamePlayer? victim;
  final bool hit;
  final VoidCallback onClear;

  const _StealResult({required this.thief, required this.victim, required this.hit, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final victimName = victim?.name ?? '?';
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: hit ? TouchlyColors.cardGreen : TouchlyColors.brandRed,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Icon(hit ? Icons.check_rounded : Icons.close_rounded, color: Colors.white, size: 18),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          hit
              ? 'Réussi : +1 point pour ${thief.name}, −1 pour $victimName.'
              : 'Raté contre $victimName : pas de point, la carte est perdue.',
          style: const TextStyle(color: TouchlyColors.white, fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(width: 8),
      _ResPill(label: 'Modifier', selected: false, onTap: onClear),
    ]);
  }
}

class _ResPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ResPill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? TouchlyColors.yellow.withOpacity(0.2) : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: selected
                ? TouchlyColors.yellow.withOpacity(0.6)
                : Colors.white.withOpacity(0.1)),
      ),
      child: Text(label,
          style: TextStyle(
              color: selected ? TouchlyColors.yellow : TouchlyColors.textSub,
              fontSize: 12,
              fontWeight: FontWeight.w700)),
    ),
  );
}

class _EliminationReminderCard extends StatelessWidget {
  final List<GamePlayer> players;
  const _EliminationReminderCard({required this.players});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(TouchlyColors.surface, TouchlyColors.danger, 0.35)!, TouchlyColors.surface],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: TouchlyColors.danger, width: 2),
      boxShadow: [BoxShadow(color: Color.lerp(TouchlyColors.danger, TouchlyColors.ink, 0.5)!, offset: const Offset(0, 4))],
    ),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('💀', style: TextStyle(fontSize: 18)),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          '${players.map((p) => p.name).join(', ')} '
          '${players.length > 1 ? 'seront éliminés' : 'sera éliminé'} (3e bombe). '
          'Avec 1 ou 2 bombes, on continue à jouer normalement.',
          style: const TextStyle(color: TouchlyColors.white, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w700),
        ),
      ),
    ]),
  );
}
