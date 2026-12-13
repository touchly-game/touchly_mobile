import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/championship_rules.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/data/pending_round_queue.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/pages/championship_page.dart';
import 'package:touchly/features/championship/widgets/championship_widgets.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/theme/touchly_theme.dart';

/// Nom + emoji + couleur d'un championnat.
class ChampionshipIdentity {
  final String name;
  final String emoji;
  final int colorIndex;
  const ChampionshipIdentity({required this.name, required this.emoji, required this.colorIndex});
}

/// Formulaire d'identité : nom libre (avec idées), emoji, couleur et
/// aperçu en direct. Utilisé à la création, à la modification et au
/// lancement d'une partie ("Nouveau championnat").
class ChampionshipIdentityForm extends StatelessWidget {
  final TextEditingController nameController;
  final String emoji;
  final int colorIndex;
  final String previewSubtitle;
  final ValueChanged<String> onEmoji;
  final ValueChanged<int> onColor;
  final VoidCallback onChanged;

  const ChampionshipIdentityForm({
    super.key,
    required this.nameController,
    required this.emoji,
    required this.colorIndex,
    required this.previewSubtitle,
    required this.onEmoji,
    required this.onColor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ChampionshipIdentityPreview(
        name: nameController.text,
        emoji: emoji,
        colorIndex: colorIndex,
        subtitle: previewSubtitle,
      ),
      const SizedBox(height: 20),
      const _Label('NOM DU CHAMPIONNAT'),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: touchlySticker(color: Colors.white, radius: 18, depth: 3.5),
        child: TextField(
          controller: nameController,
          maxLength: ChampionshipRules.maxNameLength,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => onChanged(),
          cursorColor: TouchlyColors.ink,
          style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.ink, fontSize: 17, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            border: InputBorder.none,
            counterText: '',
            hintText: 'Les Légendes du Jeudi soir',
            hintStyle: TextStyle(color: TouchlyColors.ink.withOpacity(0.35), fontWeight: FontWeight.w600),
          ),
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 34,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: ChampionshipStyle.nameIdeas.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final idea = ChampionshipStyle.nameIdeas[i];
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                nameController.text = idea;
                nameController.selection = TextSelection.collapsed(offset: idea.length);
                onChanged();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: TouchlyColors.yellow,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: TouchlyColors.ink, width: 2),
                ),
                child: Text('✨ $idea',
                    style: const TextStyle(color: TouchlyColors.ink, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 20),
      const _Label('EMOJI'),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in ChampionshipStyle.emojis)
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onEmoji(e);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: e == emoji ? TouchlyColors.yellow : Colors.white,
                border: Border.all(
                  color: TouchlyColors.ink,
                  width: e == emoji ? 3 : 2,
                ),
              ),
              child: Center(child: Text(e, style: const TextStyle(fontSize: 21))),
            ),
          ),
      ]),
      const SizedBox(height: 20),
      const _Label('COULEUR'),
      const SizedBox(height: 8),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (var i = 0; i < ChampionshipStyle.palette.length; i++)
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onColor(i);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ChampionshipStyle.palette[i],
                border: Border.all(color: i == colorIndex ? Colors.white : TouchlyColors.ink, width: i == colorIndex ? 4 : 2),
                boxShadow: i == colorIndex
                    ? const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 3))]
                    : null,
              ),
              child: i == colorIndex ? const Icon(Icons.check_rounded, size: 18, color: TouchlyColors.navy) : null,
            ),
          ),
      ]),
    ]);
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2));
}

/// Feuille "Nouveau championnat" au lancement d'une partie : nom, emoji,
/// couleur. Les participants sont ceux déjà saisis.
Future<ChampionshipIdentity?> showChampionshipIdentitySheet(
  BuildContext context, {
  required int playerCount,
  ChampionshipIdentity? initial,
}) {
  return showModalBottomSheet<ChampionshipIdentity>(
    context: context,
    isScrollControlled: true,
    shape: TouchlyTheme.sheetShape,
    builder: (_) => _IdentitySheet(playerCount: playerCount, initial: initial),
  );
}

class _IdentitySheet extends StatefulWidget {
  final int playerCount;
  final ChampionshipIdentity? initial;
  const _IdentitySheet({required this.playerCount, this.initial});

  @override
  State<_IdentitySheet> createState() => _IdentitySheetState();
}

class _IdentitySheetState extends State<_IdentitySheet> {
  late final TextEditingController _name = TextEditingController(text: widget.initial?.name ?? '');
  late String _emoji = widget.initial?.emoji ?? '🏆';
  late int _color = widget.initial?.colorIndex ?? 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _name.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Nouveau championnat',
                style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 22, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
            const SizedBox(height: 4),
            const Text('Cette partie sera la manche n°1. Vous la reprendrez lors de vos prochaines soirées.',
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 13, height: 1.35)),
            const SizedBox(height: 16),
            ChampionshipIdentityForm(
              nameController: _name,
              emoji: _emoji,
              colorIndex: _color,
              previewSubtitle: '${widget.playerCount} participants · Manche 1 · x1.0',
              onEmoji: (e) => setState(() => _emoji = e),
              onColor: (c) => setState(() => _color = c),
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: 22),
            YellowButton(
              label: 'Valider',
              icon: Icons.check_rounded,
              onTap: valid
                  ? () => Navigator.pop(
                        context,
                        ChampionshipIdentity(name: _name.text.trim(), emoji: _emoji, colorIndex: _color),
                      )
                  : null,
            ),
          ]),
        ),
      ),
    );
  }
}

/// Création d'un championnat (nom + équipe), ou modification
/// (identité + prénoms) si [editing] est fourni.
class ChampionshipCreatePage extends StatefulWidget {
  final List<String> initialPlayers;
  final Championship? editing;
  const ChampionshipCreatePage({super.key, this.initialPlayers = const [], this.editing});

  @override
  State<ChampionshipCreatePage> createState() => _ChampionshipCreatePageState();
}

class _ChampionshipCreatePageState extends State<ChampionshipCreatePage> {
  final _repo = ChampionshipRepository.instance;
  final _requestId = newUuidV4();

  late final TextEditingController _name;
  late String _emoji;
  late int _color;
  late final List<TextEditingController> _players;
  bool _saving = false;

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final c = widget.editing;
    _name = TextEditingController(text: c?.name ?? '');
    _emoji = c?.emoji ?? '🏆';
    _color = c?.colorIndex ?? 0;
    if (c != null) {
      _players = [for (final p in c.players) TextEditingController(text: p.name)];
    } else {
      final names = widget.initialPlayers.take(ChampionshipRules.maxPlayers).toList();
      _players = [
        for (final n in names) TextEditingController(text: n),
        for (var i = names.length; i < ChampionshipRules.minPlayers; i++) TextEditingController(),
      ];
    }
  }

  @override
  void dispose() {
    _name.dispose();
    for (final c in _players) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _names => [for (final c in _players) c.text.trim()];

  String? get _problem {
    if (_name.text.trim().isEmpty) return 'Donne un nom à ton championnat';
    final names = _names;
    if (names.any((n) => n.isEmpty)) return 'Chaque participant a besoin d\'un prénom';
    if (names.map((n) => n.toLowerCase()).toSet().length != names.length) {
      return 'Deux participants ont le même prénom';
    }
    return null;
  }

  Future<void> _save() async {
    final problem = _problem;
    if (problem != null) {
      showTouchlySnack(context, problem, error: true);
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    try {
      final editing = widget.editing;
      if (editing == null) {
        final created = await _repo.create(
          name: _name.text,
          emoji: _emoji,
          colorIndex: _color,
          players: _names,
          requestId: _requestId,
        );
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => ChampionshipPage(championshipId: created.id, initial: created, justCreated: true),
        ));
        return;
      }

      if (editing.name != _name.text.trim() || editing.emoji != _emoji || editing.colorIndex != _color) {
        await _repo.update(editing.id, name: _name.text, emoji: _emoji, colorIndex: _color);
      }
      // Renommages : d'abord sous un nom provisoire si deux joueurs
      // échangent leurs prénoms, pour ne jamais créer de doublon.
      final changes = <ChampionshipPlayer, String>{
        for (var i = 0; i < editing.players.length; i++)
          if (editing.players[i].name != _players[i].text.trim()) editing.players[i]: _players[i].text.trim(),
      };
      final swaps = changes.entries
          .where((e) => editing.players.any((p) => p.id != e.key.id && p.name.toLowerCase() == e.value.toLowerCase()))
          .toList();
      for (final e in swaps) {
        await _repo.renamePlayer(e.key.id, '⏳${e.key.position}');
      }
      for (final e in changes.entries) {
        await _repo.renamePlayer(e.key.id, e.value);
      }
      if (!mounted) return;
      showTouchlySnack(context, 'Modifications enregistrées ✅');
      Navigator.pop(context, true);
    } on ChampionshipException catch (e) {
      if (mounted) showTouchlySnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _addPlayer() {
    if (_players.length >= ChampionshipRules.maxPlayers) return;
    HapticFeedback.selectionClick();
    setState(() => _players.add(TextEditingController()));
  }

  void _removePlayer(int i) {
    if (_players.length <= ChampionshipRules.minPlayers) return;
    HapticFeedback.selectionClick();
    setState(() => _players.removeAt(i).dispose());
  }

  @override
  Widget build(BuildContext context) {
    final count = _players.length;
    return Scaffold(
      backgroundColor: TouchlyColors.bgDeep,
      body: TouchlyBackground(
        child: SafeArea(
          child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.content,
                child: Column(children: [
            ChampionshipTopBar(title: _editing ? 'Modifier le championnat' : 'Nouveau championnat'),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                children: [
                  if (!_editing) ...[
                    const Text('Créez votre compétition',
                        style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 24, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
                    const SizedBox(height: 4),
                    const Text(
                      'Un nom, une équipe, et vos scores s\'additionnent soirée après soirée. '
                      'Chaque nouvelle manche rapporte un peu plus : x1.0, x1.1, x1.2…',
                      style: TextStyle(color: TouchlyColors.textSub, fontSize: 13.5, height: 1.4),
                    ),
                    const SizedBox(height: 18),
                  ],
                  ChampionshipIdentityForm(
                    nameController: _name,
                    emoji: _emoji,
                    colorIndex: _color,
                    previewSubtitle: _editing
                        ? '${widget.editing!.roundsPlayed} manches · ${widget.editing!.players.length} participants'
                        : '$count participants · Manche 1 · x1.0',
                    onEmoji: (e) => setState(() => _emoji = e),
                    onColor: (c) => setState(() => _color = c),
                    onChanged: () => setState(() {}),
                  ),
                  const SizedBox(height: 24),
                  const _Label('L\'ÉQUIPE'),
                  const SizedBox(height: 4),
                  Text(
                    _editing
                        ? 'Corrige un prénom si besoin : les scores restent attachés au joueur.'
                        : 'Les mêmes joueurs à chaque manche (les absents garderont leurs points).',
                    style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < _players.length; i++)
                    Padding(
                      key: ObjectKey(_players[i]),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: touchlySticker(color: Colors.white, radius: 18, depth: 3.5),
                        child: Row(children: [
                          ChampionshipAvatar(
                              name: _players[i].text.isEmpty ? '${i + 1}' : _players[i].text, position: i, size: 34),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _players[i],
                              maxLength: ChampionshipRules.maxPlayerNameLength,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              cursorColor: TouchlyColors.ink,
                              style: const TextStyle(
                                  fontFamily: TouchlyFonts.card, color: TouchlyColors.ink, fontSize: 16, fontWeight: FontWeight.w800),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                counterText: '',
                                hintText: 'Prénom ou pseudo du joueur ${i + 1}',
                                hintStyle: TextStyle(color: TouchlyColors.ink.withOpacity(0.35), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          if (!_editing && _players.length > ChampionshipRules.minPlayers)
                            GestureDetector(
                              onTap: () => _removePlayer(i),
                              child: Icon(Icons.close_rounded, color: TouchlyColors.ink.withOpacity(0.5), size: 20),
                            ),
                        ]),
                      ),
                    ),
                  if (!_editing && _players.length < ChampionshipRules.maxPlayers)
                    TextButton.icon(
                      onPressed: _addPlayer,
                      icon: const Icon(Icons.add_rounded, color: TouchlyColors.yellow),
                      label: const Text('Ajouter un joueur',
                          style: TextStyle(color: TouchlyColors.yellow, fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: YellowButton(
                label: _editing ? 'Enregistrer' : 'Créer le championnat',
                icon: _editing ? Icons.check_rounded : Icons.emoji_events_rounded,
                loading: _saving,
                onTap: _problem == null ? _save : null,
              ),
            ),
          ]),
              ),
        ),
      ),
    );
  }
}
