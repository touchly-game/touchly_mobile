import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';
import 'package:touchly/features/economy/data/points_purchase_service.dart';
import 'package:touchly/features/economy/economy_rules.dart';

/// Ouvre la fiche d'achat du pack de 1000 points.
/// Renvoie le nouveau solde si l'achat a réussi.
Future<int?> showBuyPointsSheet(BuildContext context) {
  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const _BuyPointsSheet(),
  );
}

class _BuyPointsSheet extends StatefulWidget {
  const _BuyPointsSheet();

  @override
  State<_BuyPointsSheet> createState() => _BuyPointsSheetState();
}

class _BuyPointsSheetState extends State<_BuyPointsSheet> {
  final _service = PointsPurchaseService.instance;
  StreamSubscription<PointsPurchaseEvent>? _sub;
  bool _busy = false;
  String? _error;
  String _price = EconomyRules.pointsPackFallbackPrice;

  @override
  void initState() {
    super.initState();
    _service.init();
    _sub = _service.events.listen(_onEvent);
    _service.loadProduct().then((_) {
      if (mounted) setState(() => _price = _service.displayPrice);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _onEvent(PointsPurchaseEvent e) {
    if (!mounted) return;
    switch (e.state) {
      case PurchaseState.pending:
        setState(() => _busy = true);
        break;
      case PurchaseState.canceled:
        setState(() => _busy = false);
        break;
      case PurchaseState.error:
        setState(() {
          _busy = false;
          _error = e.message;
        });
        break;
      case PurchaseState.success:
        HapticFeedback.heavyImpact();
        Navigator.of(context).pop(e.balance);
        break;
    }
  }

  Future<void> _buy() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final started = await _service.buyPointsPack();
    if (!started && mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: TouchlyColors.sheet,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 44, height: 5,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(height: 22),
        Container(
          width: 84, height: 84,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: TouchlyColors.primaryButtonGradient,
            boxShadow: [BoxShadow(color: TouchlyColors.yellow.withOpacity(0.45), blurRadius: 28)],
          ),
          child: const Icon(Icons.bolt_rounded, color: TouchlyColors.navy, size: 46),
        ),
        const SizedBox(height: 16),
        Text('${EconomyRules.pointsPackAmount} points Touchly',
            style: const TextStyle(
                color: TouchlyColors.white, fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(
          'De quoi débloquer ${EconomyRules.pointsPackAmount ~/ EconomyRules.themeUnlockCost} thèmes '
          'ou ${EconomyRules.pointsPackAmount ~/ EconomyRules.extensionCost} extensions de questions.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: TouchlyColors.textSub, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 18),
        _Line(icon: Icons.style_rounded, text: '1 thème = ${EconomyRules.themeUnlockCost} pts'),
        _Line(
            icon: Icons.add_circle_outline_rounded,
            text: '+${EconomyRules.extensionSize} questions = ${EconomyRules.extensionCost} pts'),
        _Line(
            icon: Icons.sports_esports_rounded,
            text: 'Une partie complète rapporte ${EconomyRules.pointsFullGame} pts'),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: TouchlyColors.error, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ],
        const SizedBox(height: 20),
        YellowButton(
          label: 'Acheter pour $_price',
          icon: Icons.shopping_bag_rounded,
          loading: _busy,
          onTap: _buy,
        ),
        const SizedBox(height: 10),
        Text('Paiement sécurisé via ton store (App Store / Google Play)',
            style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.6), fontSize: 11)),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Line({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 17, color: TouchlyColors.yellow),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: TouchlyColors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}
