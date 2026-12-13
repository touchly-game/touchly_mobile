import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/championship/championship_rules.dart';
import 'package:touchly/features/championship/data/championship_repository.dart';
import 'package:touchly/features/championship/data/pending_round_queue.dart';
import 'package:touchly/features/championship/data/team_photo_picker.dart';
import 'package:touchly/features/championship/models/championship.dart';
import 'package:touchly/features/championship/widgets/championship_widgets.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/widgets/unlock_button.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

// ─────────────────────────────────────────────
//  Ajouter un joueur (payant en points Touchly)
// ─────────────────────────────────────────────

/// Fenêtre « Ajouter un joueur » : coût, solde, prénom, validation.
/// Renvoie le prénom ajouté, ou null si rien n'a été fait.
/// [onBuyPoints] ouvre la boutique quand le solde ne suffit pas.
Future<String?> showAddPlayerSheet(
  BuildContext context,
  Championship championship, {
  required Future<void> Function() onBuyPoints,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddPlayerSheet(championship: championship, onBuyPoints: onBuyPoints),
  );
}

class _AddPlayerSheet extends StatefulWidget {
  final Championship championship;
  final Future<void> Function() onBuyPoints;
  const _AddPlayerSheet({required this.championship, required this.onBuyPoints});

  @override
  State<_AddPlayerSheet> createState() => _AddPlayerSheetState();
}

class _AddPlayerSheetState extends State<_AddPlayerSheet> {
  static const _cost = EconomyRules.championshipPlayerCost;

  final _name = TextEditingController();
  // Même identifiant pour tous les essais de cette fenêtre : un double
  // appui ou un nouvel essai après coupure réseau ne débite qu'une fois.
  final _requestId = newUuidV4();

  int? _balance;
  bool _busy = false;
  String? _error;

  Championship get _c => widget.championship;

  @override
  void initState() {
    super.initState();
    _refreshBalance();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _refreshBalance() async {
    final w = await EconomyRepository.instance.fetchWallet();
    if (mounted) setState(() => _balance = w.balance);
  }

  /// Contrôles locaux (le serveur refait les mêmes, il a le dernier mot).
  String? _validate(String raw) {
    final name = raw.trim();
    if (name.isEmpty) return 'Écris le prénom du nouveau joueur.';
    if (name.length > ChampionshipRules.maxPlayerNameLength) {
      return 'Prénom trop long (${ChampionshipRules.maxPlayerNameLength} caractères max).';
    }
    if (_c.players.any((p) => p.name.trim().toLowerCase() == name.toLowerCase())) {
      return '« $name » fait déjà partie de l\'équipe.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final err = _validate(_name.text);
    if (err != null) {
      setState(() => _error = err);
      HapticFeedback.lightImpact();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final name = _name.text.trim();
      await ChampionshipRepository.instance.addPlayer(_c.id, name, requestId: _requestId);
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, name);
    } on ChampionshipException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
      if (e.code == 'championship_insufficient_points') _refreshBalance();
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = _balance;
    final full = _c.players.length >= ChampionshipRules.maxPlayers;
    final enough = balance != null && balance >= _cost;
    final insets = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: insets),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: touchlySheetDecoration(),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              TeamPhoto(championship: _c, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('AJOUTER UN JOUEUR',
                      style: TextStyle(
                          color: TouchlyColors.yellow, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                  Text(_c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 17, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Text(
              'Le nouveau joueur commence à 0 point, dès la prochaine manche. '
              'Les scores, l\'historique et le multiplicateur ne changent pas.',
              style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.95), fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            if (full)
              _Info(
                icon: Icons.groups_rounded,
                text: 'L\'équipe est complète (${ChampionshipRules.maxPlayers} joueurs maximum).',
              )
            else ...[
              TextField(
                controller: _name,
                enabled: !_busy,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                maxLength: ChampionshipRules.maxPlayerNameLength,
                style: const TextStyle(color: TouchlyColors.white, fontWeight: FontWeight.w800, fontSize: 16),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => enough ? _submit() : null,
                decoration: InputDecoration(
                  hintText: 'Prénom du nouveau joueur',
                  hintStyle: const TextStyle(color: TouchlyColors.textSub),
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.06),
                  prefixIcon: const Icon(Icons.person_add_alt_1_rounded, color: TouchlyColors.yellow),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: _error == null
                    ? const SizedBox(height: 12)
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                        child: Text(_error!,
                            style: const TextStyle(
                                color: TouchlyColors.danger, fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ),
              ),
              const SizedBox(height: 4),
              if (balance == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(color: TouchlyColors.yellow, strokeWidth: 2.4)),
                  ),
                )
              else
                PointsLedger(balance: balance, price: _cost),
              const SizedBox(height: 16),
              if (balance != null && !enough) ...[
                _Info(
                  icon: Icons.bolt_rounded,
                  text: 'Il te manque ${_cost - balance} pts. Ton solde n\'a pas été touché.',
                ),
                const SizedBox(height: 12),
                YellowButton(
                  label: 'OBTENIR DES POINTS',
                  icon: Icons.storefront_rounded,
                  onTap: () async {
                    await widget.onBuyPoints();
                    if (mounted) _refreshBalance();
                  },
                ),
              ] else
                UnlockButton(
                  title: 'Ajouter le joueur',
                  price: _cost,
                  state: _busy
                      ? UnlockButtonState.busy
                      : (balance == null ? UnlockButtonState.locked : UnlockButtonState.available),
                  onTap: _submit,
                  expanded: true,
                ),
            ],
            const SizedBox(height: 6),
            TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: const Text('Annuler', style: TextStyle(color: TouchlyColors.textSub, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Info({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          Icon(icon, color: TouchlyColors.yellow, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: TouchlyColors.white, fontSize: 13, fontWeight: FontWeight.w600, height: 1.35)),
          ),
        ]),
      );
}

// ─────────────────────────────────────────────
//  Photo d'équipe
// ─────────────────────────────────────────────

enum TeamPhotoAction { camera, gallery, remove }

/// Menu « Photo d'équipe » : prendre / choisir / supprimer.
Future<TeamPhotoAction?> showTeamPhotoMenu(BuildContext context, Championship c) {
  return showModalBottomSheet<TeamPhotoAction>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: touchlySheetDecoration(),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(height: 16),
          TeamPhoto(championship: c, size: 84),
          const SizedBox(height: 10),
          Text(c.hasPhoto ? 'Photo d\'équipe' : 'Ajoute une photo d\'équipe',
              style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 17, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
          const SizedBox(height: 4),
          const Text('Visible uniquement sur ton compte.',
              style: TextStyle(color: TouchlyColors.textSub, fontSize: 12.5)),
          const SizedBox(height: 14),
          _MenuTile(
            icon: Icons.photo_camera_rounded,
            label: 'Prendre une photo',
            onTap: () => Navigator.pop(ctx, TeamPhotoAction.camera),
          ),
          _MenuTile(
            icon: Icons.photo_library_rounded,
            label: c.hasPhoto ? 'Remplacer depuis la galerie' : 'Choisir dans la galerie',
            onTap: () => Navigator.pop(ctx, TeamPhotoAction.gallery),
          ),
          if (c.hasPhoto)
            _MenuTile(
              icon: Icons.delete_outline_rounded,
              label: 'Supprimer la photo',
              color: TouchlyColors.danger,
              onTap: () => Navigator.pop(ctx, TeamPhotoAction.remove),
            ),
        ]),
      ),
    ),
  );
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _MenuTile({required this.icon, required this.label, required this.onTap, this.color = TouchlyColors.white});

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(icon, color: color == TouchlyColors.white ? TouchlyColors.yellow : color),
        title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
      );
}

/// Source image_picker correspondant à l'action choisie.
TeamPhotoSource? teamPhotoSourceOf(TeamPhotoAction a) => switch (a) {
      TeamPhotoAction.camera => TeamPhotoSource.camera,
      TeamPhotoAction.gallery => TeamPhotoSource.gallery,
      TeamPhotoAction.remove => null,
    };
