import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/championship_rules.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/pages/championship_create_page.dart';
import 'package:touchly/features/championship/widgets/championship_widgets.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/theme/touchly_theme.dart';

/// Choix fait au lancement d'une partie.
class ChampionshipModeChoice {
  /// Nouveau championnat : cette partie sera la manche 1.
  final ChampionshipIdentity? newChampionship;

  /// Championnat existant à poursuivre.
  final Championship? existing;

  const ChampionshipModeChoice.classic()
      : newChampionship = null,
        existing = null;
  const ChampionshipModeChoice.create(ChampionshipIdentity this.newChampionship) : existing = null;
  const ChampionshipModeChoice.resume(Championship this.existing) : newChampionship = null;

  bool get isClassic => newChampionship == null && existing == null;
}

/// Ligne discrète sur l'écran des joueurs : "Partie classique" par
/// défaut, un appui permet d'enregistrer la partie en championnat.
class ChampionshipModeTile extends StatelessWidget {
  final ChampionshipIdentity? newChampionship;
  final VoidCallback onTap;
  final VoidCallback onClear;
  const ChampionshipModeTile({super.key, required this.newChampionship, required this.onTap, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final n = newChampionship;
    final active = n != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          gradient: active ? ChampionshipStyle.cardGradient(n.colorIndex) : null,
          color: active ? null : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? ChampionshipStyle.accent(n.colorIndex).withOpacity(0.7) : Colors.white.withOpacity(0.12),
          ),
        ),
        child: Row(children: [
          Text(active ? n.emoji : '🏆', style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(active ? n.name : 'Partie classique',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
              Text(
                active ? 'Nouveau championnat · Manche 1 · x1.0' : 'Enregistrer cette partie dans un championnat ?',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
          if (active)
            IconButton(
              onPressed: onClear,
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close_rounded, color: TouchlyColors.textSub.withOpacity(0.8), size: 18),
            )
          else
            const Icon(Icons.chevron_right_rounded, color: TouchlyColors.textSub),
        ]),
      ),
    );
  }
}

/// "Comment souhaitez-vous jouer ?"
Future<ChampionshipModeChoice?> showChampionshipModeSheet(
  BuildContext context, {
  required int playerCount,
  ChampionshipIdentity? current,
}) {
  return showModalBottomSheet<ChampionshipModeChoice>(
    context: context,
    isScrollControlled: true,
    shape: TouchlyTheme.sheetShape,
    builder: (_) => _ModeSheet(playerCount: playerCount, current: current),
  );
}

class _ModeSheet extends StatefulWidget {
  final int playerCount;
  final ChampionshipIdentity? current;
  const _ModeSheet({required this.playerCount, this.current});

  @override
  State<_ModeSheet> createState() => _ModeSheetState();
}

class _ModeSheetState extends State<_ModeSheet> {
  late final Future<List<Championship>> _active = ChampionshipRepository.instance
      .fetchChampionships()
      .then((list) => list.where((c) => c.isActive).toList());

  Future<void> _createNew() async {
    final identity = await showChampionshipIdentitySheet(
      context,
      playerCount: widget.playerCount,
      initial: widget.current,
    );
    if (identity != null && mounted) Navigator.pop(context, ChampionshipModeChoice.create(identity));
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Comment souhaitez-vous jouer ?',
              style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 21, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
          const SizedBox(height: 16),
          _Option(
            emoji: '🎮',
            title: 'Partie classique',
            subtitle: 'Jouer sans enregistrer de championnat.',
            selected: widget.current == null,
            onTap: () => Navigator.pop(context, const ChampionshipModeChoice.classic()),
          ),
          _Option(
            emoji: '🏆',
            title: 'Nouveau championnat',
            subtitle: 'Créer une compétition et enregistrer cette partie comme manche 1.',
            selected: widget.current != null,
            onTap: _createNew,
          ),
          const SizedBox(height: 10),
          const Text('CONTINUER UN CHAMPIONNAT',
              style: TextStyle(color: TouchlyColors.textSub, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          FutureBuilder<List<Championship>>(
            future: _active,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                    child: SizedBox(
                        width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: TouchlyColors.yellow)),
                  ),
                );
              }
              if (snap.hasError) {
                return const _Hint('Connexion impossible pour charger vos championnats.');
              }
              final list = snap.data ?? const [];
              if (list.isEmpty) return const _Hint('Aucun championnat en cours pour l\'instant.');
              return Column(children: [
                for (final c in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Pressable(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(context, ChampionshipModeChoice.resume(c));
                      },
                      pressedScale: 0.98,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: ChampionshipStyle.cardGradient(c.colorIndex),
                          border: Border.all(color: ChampionshipStyle.accent(c.colorIndex).withOpacity(0.5)),
                        ),
                        child: Row(children: [
                          TeamPhoto(championship: c, size: 42),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: TouchlyColors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
                              Text(c.players.map((p) => p.name).join(', '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600)),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text('Manche ${c.nextRoundNumber}',
                                style: const TextStyle(color: TouchlyColors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 3),
                            MultiplierChip(tenths: c.nextMultiplierTenths),
                          ]),
                        ]),
                      ),
                    ),
                  ),
                Text(
                  'L\'équipe enregistrée remplacera les joueurs saisis (vous pourrez indiquer les absents).',
                  style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.8), fontSize: 11.5, height: 1.35),
                ),
              ]);
            },
          ),
          const SizedBox(height: 6),
          Text(
            'Multiplicateur : ${ChampionshipRules.formatMultiplier(10)} à la manche 1, puis +0.1 à chaque manche validée.',
            textAlign: TextAlign.center,
            style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.7), fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _Option({required this.emoji, required this.title, required this.subtitle, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Pressable(
          onTap: onTap,
          pressedScale: 0.98,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: selected ? TouchlyColors.yellow.withOpacity(0.12) : Colors.white.withOpacity(0.05),
              border: Border.all(color: selected ? TouchlyColors.yellow : Colors.white.withOpacity(0.10), width: selected ? 2 : 1),
            ),
            child: Row(children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, height: 1.3, fontWeight: FontWeight.w600)),
                ]),
              ),
              if (selected) const Icon(Icons.check_circle_rounded, color: TouchlyColors.yellow, size: 22),
            ]),
          ),
        ),
      );
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(text, style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13)),
      );
}
