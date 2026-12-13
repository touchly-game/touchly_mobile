import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/widgets/touchly_ui.dart' show ThemeThumb;
import 'package:touchly/features/economy/adult_content_gate.dart';
import 'package:touchly/features/economy/data/economy_repository.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';
import 'package:touchly/features/economy/models/wallet.dart';
import 'package:touchly/features/economy/widgets/economy_widgets.dart';
import 'package:touchly/features/economy/widgets/unlock_button.dart';

/// Parcours de déblocage unique (boutique, Touchly Mix…) : confirmation
/// 18+ si besoin, vérification du solde, confirmation avec le solde
/// après achat, appel serveur, message de résultat.
/// Le serveur reste seul juge (prix, solde, doublons).
class UnlockFlow {
  UnlockFlow._();

  static final _repo = EconomyRepository.instance;

  /// État du bouton de déblocage d'un thème.
  static UnlockButtonState themeButtonState(AppTheme theme, int balance, {bool busy = false, bool owned = false}) {
    if (owned) return UnlockButtonState.owned;
    if (busy) return UnlockButtonState.busy;
    return balance >= theme.pointPrice ? UnlockButtonState.available : UnlockButtonState.insufficient;
  }

  /// État du bouton d'extension de questions d'un thème possédé.
  static UnlockButtonState extensionButtonState(ThemeProgress progress, Wallet wallet, {bool busy = false}) {
    if (progress.isComplete) return UnlockButtonState.owned;
    if (busy) return UnlockButtonState.busy;
    if (wallet.extensionCredits <= 0) return UnlockButtonState.locked;
    return wallet.balance >= EconomyRules.extensionCost ? UnlockButtonState.available : UnlockButtonState.insufficient;
  }

  /// Débloque un thème. Renvoie le résultat serveur (null si annulé).
  static Future<UnlockResult?> unlockTheme(
    BuildContext context,
    AppTheme theme, {
    required int balance,
    ValueChanged<bool>? onBusy,
    VoidCallback? onBuyPoints,
  }) async {
    if (theme.isAdult && !await AdultContentGate.ensure(context, theme: theme)) return null;
    if (!context.mounted) return null;

    if (balance < theme.pointPrice) {
      await showUnlockResult(
        context,
        UnlockResult(ok: false, error: UnlockError.insufficientPoints, balance: balance, price: theme.pointPrice),
        onBuyPoints: onBuyPoints,
      );
      return null;
    }

    final ok = await showUnlockConfirmSheet(
      context,
      leading: ThemeThumb(theme: theme, size: 72, radius: 22),
      title: theme.name,
      subtitle: 'Tu débloques 50 % de ses questions, et le droit à 1 extension '
          'de ${EconomyRules.extensionSize} questions.',
      price: theme.pointPrice,
      balance: balance,
    );
    if (!ok || !context.mounted) return null;

    onBusy?.call(true);
    HapticFeedback.mediumImpact();
    final result = await _repo.unlockTheme(theme.id);
    onBusy?.call(false);
    if (!context.mounted) return result;
    await showUnlockResult(
      context,
      result,
      successMessage: '${theme.emoji}  « ${theme.name} » débloqué !',
      onBuyPoints: onBuyPoints,
    );
    return result;
  }

  /// Ajoute une extension de questions à un thème possédé.
  static Future<UnlockResult?> unlockExtension(
    BuildContext context,
    AppTheme theme,
    ThemeProgress progress, {
    required Wallet wallet,
    ValueChanged<bool>? onBusy,
    VoidCallback? onBuyPoints,
    VoidCallback? onUnlockTheme,
  }) async {
    if (wallet.extensionCredits <= 0) {
      await showNeedThemeDialog(context, onUnlockTheme: onUnlockTheme);
      return null;
    }
    if (wallet.balance < EconomyRules.extensionCost) {
      await showUnlockResult(
        context,
        UnlockResult(
            ok: false, error: UnlockError.insufficientPoints, balance: wallet.balance, price: EconomyRules.extensionCost),
        onBuyPoints: onBuyPoints,
      );
      return null;
    }

    final gain = progress.nextExtensionGain;
    final ok = await showUnlockConfirmSheet(
      context,
      leading: ThemeThumb(theme: theme, size: 64, radius: 20),
      title: '+$gain questions',
      subtitle: '« ${theme.name} » passe à ${progress.availableQuestions + gain} questions disponibles.',
      price: EconomyRules.extensionCost,
      balance: wallet.balance,
      cta: 'Ajouter',
    );
    if (!ok || !context.mounted) return null;

    onBusy?.call(true);
    HapticFeedback.mediumImpact();
    final result = await _repo.unlockExtension(theme.id);
    onBusy?.call(false);
    if (!context.mounted) return result;
    await showUnlockResult(
      context,
      result,
      successMessage: '+$gain questions dans « ${theme.name} » !',
      onUnlockTheme: onUnlockTheme,
      onBuyPoints: onBuyPoints,
    );
    return result;
  }
}
