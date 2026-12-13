import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/pages/championship_create_page.dart';
import 'package:touchly/features/championship/pages/championship_page.dart';
import 'package:touchly/features/championship/widgets/championship_widgets.dart';

/// Tous les championnats du compte : en cours, puis terminés.
class ChampionshipListPage extends StatefulWidget {
  const ChampionshipListPage({super.key});

  @override
  State<ChampionshipListPage> createState() => _ChampionshipListPageState();
}

class _ChampionshipListPageState extends State<ChampionshipListPage> {
  final _repo = ChampionshipRepository.instance;
  List<Championship> _items = [];
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _repo.fetchChampionships();
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = false;
      });
    } catch (e) {
      debugPrint('Championnats — liste : $e');
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Championship c) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ChampionshipPage(championshipId: c.id, initial: null)));
    if (mounted) _load();
  }

  Future<void> _create() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ChampionshipCreatePage()));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final active = _items.where((c) => c.isActive).toList();
    final finished = _items.where((c) => c.isFinished).toList();

    return Scaffold(
      backgroundColor: TouchlyColors.bgDeep,
      body: TouchlyBackground(
        child: SafeArea(
          child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.content,
                child: Column(children: [
            const ChampionshipTopBar(title: 'Mes championnats'),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: TouchlyColors.yellow, strokeWidth: 2.5))
                  : _error && _items.isEmpty
                      ? ChampionshipMessage(
                          emoji: '📡',
                          title: 'Connexion impossible',
                          subtitle: 'Tes championnats sont bien sauvegardés. Réessaie dans un instant.',
                          actionLabel: 'Réessayer',
                          onAction: () {
                            setState(() => _loading = true);
                            _load();
                          },
                        )
                      : _items.isEmpty
                          ? ChampionshipMessage(
                              emoji: '🏆',
                              title: 'Aucun championnat pour l\'instant',
                              subtitle: 'Transformez vos soirées Touchly en véritable compétition : '
                                  'mêmes joueurs, scores cumulés et un multiplicateur qui grimpe à chaque manche.',
                              actionLabel: 'Créer un championnat',
                              onAction: _create,
                            )
                          : RefreshIndicator(
                              color: TouchlyColors.yellow,
                              onRefresh: _load,
                              child: ListView(
                                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                                children: [
                                  if (active.isNotEmpty) ...[
                                    SectionHeader(title: 'En cours', count: active.length),
                                    const SizedBox(height: 12),
                                    for (var i = 0; i < active.length; i++)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: FadeSlideIn(
                                          delayMs: 50 * i,
                                          child: ChampionshipListCard(championship: active[i], onTap: () => _open(active[i])),
                                        ),
                                      ),
                                    const SizedBox(height: 14),
                                  ],
                                  if (finished.isNotEmpty) ...[
                                    SectionHeader(title: 'Terminés', count: finished.length),
                                    const SizedBox(height: 12),
                                    for (final c in finished)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: ChampionshipListCard(championship: c, onTap: () => _open(c)),
                                      ),
                                  ],
                                ],
                              ),
                            ),
            ),
            if (_items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                child: YellowButton(label: 'Créer un championnat', icon: Icons.add_rounded, onTap: _create),
              ),
          ]),
              ),
        ),
      ),
    );
  }
}
