import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/features/economy/economy_rules.dart';

/// Résultat d'un achat de points, diffusé à l'interface.
enum PurchaseState { pending, success, canceled, error }

class PointsPurchaseEvent {
  final PurchaseState state;
  final int? balance;
  final String? message;
  const PointsPurchaseEvent(this.state, {this.balance, this.message});
}

/// Achat du pack de 1000 points Touchly (achat intégré App Store / Google Play).
///
/// Sécurité : l'app ne crédite jamais les points elle-même. Le reçu est
/// envoyé à l'Edge Function `verify-points-purchase` qui le vérifie auprès
/// d'Apple/Google puis crédite le compte (une seule fois par transaction).
///
/// À appeler une fois au démarrage : `PointsPurchaseService.instance.init()`.
class PointsPurchaseService {
  PointsPurchaseService._();
  static final PointsPurchaseService instance = PointsPurchaseService._();

  final InAppPurchase _iap = InAppPurchase.instance;
  final StreamController<PointsPurchaseEvent> _events =
      StreamController<PointsPurchaseEvent>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _sub;
  ProductDetails? _product;

  Stream<PointsPurchaseEvent> get events => _events.stream;

  /// Prix affiché (celui du store si disponible, sinon 1,99 €).
  String get displayPrice => _product?.price ?? EconomyRules.pointsPackFallbackPrice;

  void init() {
    _sub ??= _iap.purchaseStream.listen(
      _onPurchases,
      onError: (Object e) => _events.add(
        const PointsPurchaseEvent(PurchaseState.error, message: 'Achat impossible pour le moment.'),
      ),
    );
  }

  Future<ProductDetails?> loadProduct() async {
    if (_product != null) return _product;
    try {
      if (!await _iap.isAvailable()) return null;
      final res = await _iap.queryProductDetails({EconomyRules.pointsPackProductId});
      if (res.productDetails.isNotEmpty) _product = res.productDetails.first;
    } catch (e) {
      debugPrint('queryProductDetails: $e');
    }
    return _product;
  }

  /// Lance l'achat. Le résultat arrive ensuite dans [events].
  Future<bool> buyPointsPack() async {
    init();
    if (Supabase.instance.client.auth.currentUser == null) {
      _events.add(const PointsPurchaseEvent(PurchaseState.error,
          message: 'Connecte-toi pour acheter des points.'));
      return false;
    }
    final product = await loadProduct();
    if (product == null) {
      _events.add(const PointsPurchaseEvent(PurchaseState.error,
          message: 'La boutique n\'est pas disponible sur cet appareil.'));
      return false;
    }
    try {
      return await _iap.buyConsumable(
        purchaseParam: PurchaseParam(
          productDetails: product,
          applicationUserName: Supabase.instance.client.auth.currentUser?.id,
        ),
      );
    } catch (e) {
      debugPrint('buyConsumable: $e');
      _events.add(const PointsPurchaseEvent(PurchaseState.error,
          message: 'Achat impossible pour le moment.'));
      return false;
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != EconomyRules.pointsPackProductId) {
        if (p.pendingCompletePurchase) await _iap.completePurchase(p);
        continue;
      }
      switch (p.status) {
        case PurchaseStatus.pending:
          _events.add(const PointsPurchaseEvent(PurchaseState.pending));
          break;
        case PurchaseStatus.canceled:
          _events.add(const PointsPurchaseEvent(PurchaseState.canceled));
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          break;
        case PurchaseStatus.error:
          _events.add(PointsPurchaseEvent(PurchaseState.error,
              message: p.error?.message ?? 'Le paiement a échoué.'));
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final balance = await _creditOnServer(p);
          if (balance != null) {
            // On ne termine l'achat qu'une fois les points crédités : en cas
            // d'échec réseau, le store le renverra au prochain lancement.
            if (p.pendingCompletePurchase) await _iap.completePurchase(p);
            _events.add(PointsPurchaseEvent(PurchaseState.success, balance: balance));
          } else {
            _events.add(const PointsPurchaseEvent(PurchaseState.error,
                message: 'Paiement reçu, crédit en attente. Relance l\'app dans un instant.'));
          }
          break;
      }
    }
  }

  Future<int?> _creditOnServer(PurchaseDetails p) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'verify-points-purchase',
        body: {
          'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
          'productId': p.productID,
          'purchaseId': p.purchaseID,
          'verificationData': p.verificationData.serverVerificationData,
        },
      );
      final data = res.data;
      if (data is Map && data['ok'] == true) {
        return (data['balance'] as num?)?.toInt();
      }
      return null;
    } catch (e) {
      debugPrint('verify-points-purchase: $e');
      return null;
    }
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
