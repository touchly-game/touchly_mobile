import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/economy_rules.dart';

/// Pastille "⚡ 120 pts".
class PointsBadge extends StatelessWidget {
  final int balance;
  final VoidCallback? onTap;
  const PointsBadge({super.key, required this.balance, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: BoxDecoration(
          color: TouchlyColors.yellow.withOpacity(0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: TouchlyColors.yellow.withOpacity(0.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.bolt_rounded, color: TouchlyColors.yellow, size: 18),
          const SizedBox(width: 3),
          Text('$balance pts',
              style: const TextStyle(
                  color: TouchlyColors.yellow, fontSize: 13.5, fontWeight: FontWeight.w900)),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            Container(
              width: 18, height: 18,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: TouchlyColors.yellow),
              child: const Icon(Icons.add_rounded, size: 14, color: TouchlyColors.navy),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Explique pourquoi une extension n'est pas possible (pas de thème débloqué)
/// et propose d'aller débloquer un thème.
Future<void> showNeedThemeDialog(BuildContext context, {VoidCallback? onUnlockTheme}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: TouchlyColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Row(children: [
        Text('🔒', style: TextStyle(fontSize: 22)),
        SizedBox(width: 10),
        Expanded(
          child: Text('Débloque d\'abord un thème',
              style: TextStyle(color: TouchlyColors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        ),
      ]),
      content: Text(
        'Les points servent d\'abord à découvrir de nouveaux thèmes.\n\n'
        'Chaque thème débloqué (${EconomyRules.themeUnlockCost} pts) te donne droit à '
        '1 extension de ${EconomyRules.extensionSize} questions (${EconomyRules.extensionCost} pts).\n'
        'Thème → extension → thème → extension…',
        style: const TextStyle(color: TouchlyColors.textSub, height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Compris', style: TextStyle(color: TouchlyColors.textSub)),
        ),
        if (onUnlockTheme != null)
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onUnlockTheme();
            },
            child: const Text('Voir les thèmes',
                style: TextStyle(color: TouchlyColors.yellow, fontWeight: FontWeight.w900)),
          ),
      ],
    ),
  );
}

/// Affiche le résultat d'un déblocage (succès ou raison de l'échec).
Future<void> showUnlockResult(
  BuildContext context,
  UnlockResult result, {
  String? successMessage,
  VoidCallback? onUnlockTheme,
  VoidCallback? onBuyPoints,
}) async {
  if (result.ok) {
    showTouchlySnack(context, successMessage ?? result.message);
    return;
  }
  switch (result.error) {
    case UnlockError.needThemeUnlock:
      await showNeedThemeDialog(context, onUnlockTheme: onUnlockTheme);
      break;
    case UnlockError.insufficientPoints:
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(result.message,
              style: const TextStyle(color: TouchlyColors.white, fontWeight: FontWeight.w600)),
          backgroundColor: TouchlyColors.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          margin: const EdgeInsets.all(16),
          action: onBuyPoints == null
              ? null
              : SnackBarAction(
                  label: 'Acheter',
                  textColor: TouchlyColors.yellow,
                  onPressed: onBuyPoints,
                ),
        ));
      break;
    default:
      showTouchlySnack(context, result.message, error: true);
  }
}
