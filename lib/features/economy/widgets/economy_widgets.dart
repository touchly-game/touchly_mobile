import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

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
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
        decoration: touchlySticker(color: TouchlyColors.yellow, radius: 20, depth: 3),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.bolt_rounded, color: TouchlyColors.ink, size: 18),
          const SizedBox(width: 2),
          Text('$balance pts',
              style: const TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.ink, fontSize: 15)),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            Container(
              width: 20, height: 20,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: TouchlyColors.ink),
              child: const Icon(Icons.add_rounded, size: 15, color: TouchlyColors.yellow),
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
      title: const Row(children: [
        Text('🔒', style: TextStyle(fontSize: 22)),
        SizedBox(width: 10),
        Expanded(
          child: Text('Débloque d\'abord un thème',
              style: TextStyle(fontFamily: TouchlyFonts.card, color: TouchlyColors.white, fontWeight: FontWeight.w900, fontSize: 18, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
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
          child: const Text('Compris', style: TextStyle(color: Colors.white70)),
        ),
        if (onUnlockTheme != null)
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onUnlockTheme();
            },
            child: const Text('Voir les thèmes'),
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
              style: const TextStyle(color: TouchlyColors.ink, fontWeight: FontWeight.w600)),
          backgroundColor: Colors.white,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: TouchlyColors.ink, width: 2.5),
          ),
          margin: const EdgeInsets.all(16),
          action: onBuyPoints == null
              ? null
              : SnackBarAction(
                  label: 'Acheter',
                  textColor: TouchlyColors.cardBlue,
                  onPressed: onBuyPoints,
                ),
        ));
      break;
    default:
      showTouchlySnack(context, result.message, error: true);
  }
}
