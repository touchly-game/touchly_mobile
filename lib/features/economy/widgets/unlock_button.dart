import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

/// États du bouton de déblocage.
enum UnlockButtonState {
  /// Solde suffisant : on peut débloquer.
  available,

  /// Solde insuffisant (le bouton reste cliquable pour expliquer).
  insufficient,

  /// Pas encore accessible (ex. extension sans thème débloqué).
  locked,

  /// Déjà débloqué / complet.
  owned,

  /// Déblocage en cours.
  busy,
}

/// Bouton unique de déblocage : ce qu'on obtient + le prix en points.
///
///   ┌─────────────┐
///   │  Débloquer  │
///   │   ⚡ 100    │
///   └─────────────┘
class UnlockButton extends StatelessWidget {
  final String title;
  final int price;
  final UnlockButtonState state;
  final VoidCallback? onTap;
  final String ownedLabel;
  /// Pleine largeur (fenêtres de confirmation).
  final bool expanded;

  const UnlockButton({
    super.key,
    required this.title,
    required this.price,
    required this.state,
    this.onTap,
    this.ownedLabel = 'Débloqué',
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final child = switch (state) {
      UnlockButtonState.owned => _owned(),
      UnlockButtonState.busy => _frame(
          key: const ValueKey('busy'),
          active: true,
          child: const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.6, color: TouchlyColors.ink),
          ),
        ),
      _ => _frame(
          key: ValueKey(state),
          active: state == UnlockButtonState.available,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (state != UnlockButtonState.available) ...[
                Icon(Icons.lock_rounded, size: 12, color: _fg),
                const SizedBox(width: 3),
              ],
              Text(title,
                  style: TextStyle(
                      color: _fg, fontSize: 12, fontWeight: FontWeight.w700, height: 1.1)),
            ]),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.bolt_rounded, size: 16, color: _fg),
              Text('$price',
                  style: TextStyle(fontFamily: TouchlyFonts.display, color: _fg, fontSize: 18, height: 1.1)),
            ]),
          ]),
        ),
    };

    return Semantics(
      button: true,
      label: state == UnlockButtonState.owned ? ownedLabel : '$title pour $price points',
      child: Pressable(
        onTap: state == UnlockButtonState.busy || state == UnlockButtonState.owned
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap?.call();
              },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: child,
        ),
      ),
    );
  }

  Color get _fg => state == UnlockButtonState.available ? TouchlyColors.ink : TouchlyColors.ink.withOpacity(0.55);

  /// Autocollant jaune (disponible) ou grisé (solde insuffisant / bloqué).
  Widget _frame({required Key key, required bool active, required Widget child}) => Container(
        key: key,
        constraints: BoxConstraints(minWidth: expanded ? double.infinity : 88, minHeight: expanded ? 56 : 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        alignment: Alignment.center,
        decoration: touchlySticker(
          color: active ? TouchlyColors.yellow : const Color(0xFFD9DEEE),
          radius: 16,
          depth: active ? 4 : 2.5,
        ),
        child: child,
      );

  Widget _owned() => Container(
        key: const ValueKey('owned'),
        constraints: BoxConstraints(minWidth: expanded ? double.infinity : 88, minHeight: expanded ? 56 : 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        alignment: Alignment.center,
        decoration: touchlySticker(color: TouchlyColors.cardGreen, radius: 16, depth: 3),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.check_circle_rounded, size: 17, color: Colors.white),
          const SizedBox(width: 5),
          Text(ownedLabel,
              style: const TextStyle(fontFamily: TouchlyFonts.display, color: Colors.white, fontSize: 14)),
        ]),
      );
}

/// Feuille de confirmation : ce qu'on débloque, le prix, le solde actuel
/// et le solde après l'opération.
Future<bool> showUnlockConfirmSheet(
  BuildContext context, {
  required Widget leading,
  required String title,
  required String subtitle,
  required int price,
  required int balance,
  String cta = 'Débloquer',
}) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(height: 18),
          leading,
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontSize: 20, fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13.5, height: 1.4)),
          const SizedBox(height: 18),
          PointsLedger(balance: balance, price: price),
          const SizedBox(height: 18),
          YellowButton(
            label: '$cta · $price pts',
            icon: Icons.bolt_rounded,
            onTap: () => Navigator.pop(ctx, true),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: Colors.white70)),
          ),
        ]),
      ),
    ),
  );
  return res ?? false;
}

/// « Ton solde 1 250 → 1 150 après ».
class PointsLedger extends StatelessWidget {
  final int balance;
  final int price;
  const PointsLedger({super.key, required this.balance, required this.price});

  @override
  Widget build(BuildContext context) {
    final after = balance - price;
    Widget cell(String label, String value, Color color) => Expanded(
          child: Column(children: [
            Text(label, style: TextStyle(color: TouchlyColors.ink.withOpacity(0.6), fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.bolt_rounded, size: 16, color: color),
              Text(value, style: TextStyle(fontFamily: TouchlyFonts.display, color: color, fontSize: 21)),
            ]),
          ]),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: touchlySticker(color: Colors.white, radius: 20, depth: 4),
      child: Row(children: [
        cell('Ton solde', '$balance', TouchlyColors.ink),
        const Icon(Icons.arrow_forward_rounded, color: TouchlyColors.ink, size: 18),
        cell('Prix', '−$price', TouchlyColors.cardRed),
        const Icon(Icons.arrow_forward_rounded, color: TouchlyColors.ink, size: 18),
        cell('Après', '$after', after >= 0 ? TouchlyColors.cardGreenDeep : TouchlyColors.brandRed),
      ]),
    );
  }
}
