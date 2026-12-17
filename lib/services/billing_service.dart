import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/services/api_client.dart';

/// Google Play product IDs (create the same IDs in Play Console).
abstract final class BillingProducts {
  static const topUp = 'laqta_topup_100';

  static String forTier(PlanTier tier, {required bool yearly}) =>
      'laqta_${tier.id}_${yearly ? 'yearly' : 'monthly'}';

  static final subscriptions = <String>{
    for (final t in PlanTier.values)
      if (t != PlanTier.free) ...[
        forTier(t, yearly: false),
        forTier(t, yearly: true),
      ],
  };

  static Set<String> get all => {...subscriptions, topUp};
  static bool isConsumable(String id) => id == topUp;
}

@immutable
class StoreProduct {
  const StoreProduct({required this.id, required this.price, this.raw});
  final String id;

  /// Localised price from the store, e.g. "SAR 19.00".
  final String price;
  final Object? raw;
}

enum StorePurchaseStatus { pending, purchased, restored, error, canceled }

@immutable
class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.token,
    required this.status,
    this.raw,
  });
  final String productId;

  /// Play purchase token (serverVerificationData).
  final String token;
  final StorePurchaseStatus status;
  final Object? raw;
}

/// The store, behind an interface so the app runs (and tests run) without
/// Google Play. Real one: [InAppPurchaseBackend].
abstract class BillingBackend {
  Future<bool> isAvailable();
  Future<List<StoreProduct>> query(Set<String> ids);
  Stream<List<StorePurchase>> get purchases;

  /// [accountId] → obfuscatedAccountId (sha256 of the uid) so the server can
  /// check the purchase belongs to this user.
  Future<bool> buy(
    StoreProduct product, {
    required bool consumable,
    required String accountId,
  });

  /// Acknowledge / consume after the server granted it.
  Future<void> finish(StorePurchase purchase, {required bool consumable});

  /// Re-emit owned purchases (renewals, ones we never finished).
  Future<void> restore({String? accountId});
}

class NoBillingBackend implements BillingBackend {
  const NoBillingBackend();
  @override
  Future<bool> isAvailable() async => false;
  @override
  Future<List<StoreProduct>> query(Set<String> ids) async => const [];
  @override
  Stream<List<StorePurchase>> get purchases => const Stream.empty();
  @override
  Future<bool> buy(
    StoreProduct product, {
    required bool consumable,
    required String accountId,
  }) async => false;
  @override
  Future<void> finish(
    StorePurchase purchase, {
    required bool consumable,
  }) async {}
  @override
  Future<void> restore({String? accountId}) async {}
}

enum BuyResult { started, soon, needsLogin, failed }

/// Play Billing flow:
///   buy → Play sheet → purchase stream → POST /v1/billing/verify (server
///   validates with Google and grants) → finish (ack/consume) → refresh /v1/me.
/// When the store or products aren't available, the UI keeps «قريباً».
class BillingService extends ChangeNotifier {
  BillingService({
    this.backend = const NoBillingBackend(),
    required this.verify,
    required this.uid,
    required this.onGranted,
  });

  final BillingBackend backend;

  /// Sends the token to the proxy; returns the new `/v1/me`.
  final Future<Map<String, dynamic>> Function(String productId, String token)
  verify;

  /// Signed-in (non-guest) uid, or null.
  final String? Function() uid;

  /// Called with the server's `/v1/me` after a grant.
  final Future<void> Function(Map<String, dynamic> me) onGranted;

  final Map<String, StoreProduct> _products = {};
  final _messages = StreamController<String>.broadcast();
  StreamSubscription<List<StorePurchase>>? _sub;
  bool _available = false;
  String? _busyProduct;

  bool get available => _available && _products.isNotEmpty;
  bool canBuy(String productId) =>
      _available && _products.containsKey(productId);
  StoreProduct? product(String id) => _products[id];
  String? get busyProduct => _busyProduct;

  /// Snackbar texts for the Plans screen.
  Stream<String> get messages => _messages.stream;

  Future<void> init() async {
    try {
      _available = await backend.isAvailable();
      if (!_available) return;
      _sub = backend.purchases.listen(_onPurchases, onError: (_) {});
      for (final p in await backend.query(BillingProducts.all)) {
        _products.putIfAbsent(p.id, () => p); // first offer = base plan
      }
    } on Object {
      _available = false;
    } finally {
      notifyListeners();
    }
  }

  /// After sign-in / on launch: re-verify owned purchases so renewals and
  /// interrupted grants reach the server ledger.
  Future<void> restore() async {
    final id = uid();
    if (!_available || id == null) return;
    try {
      await backend.restore(accountId: accountHash(id));
    } on Object {
      // best effort
    }
  }

  static String accountHash(String uid) =>
      sha256.convert(utf8.encode(uid)).toString();

  Future<BuyResult> buy(String productId) async {
    final product = _products[productId];
    if (!_available || product == null) return BuyResult.soon;
    final id = uid();
    if (id == null) return BuyResult.needsLogin;
    try {
      _busyProduct = productId;
      notifyListeners();
      final ok = await backend.buy(
        product,
        consumable: BillingProducts.isConsumable(productId),
        accountId: accountHash(id),
      );
      if (!ok) {
        _busyProduct = null;
        notifyListeners();
      }
      return ok ? BuyResult.started : BuyResult.failed;
    } on Object {
      _busyProduct = null;
      notifyListeners();
      _messages.add(AppStrings.purchaseFailed);
      return BuyResult.failed;
    }
  }

  Future<void> _onPurchases(List<StorePurchase> list) async {
    for (final p in list) {
      switch (p.status) {
        case StorePurchaseStatus.pending:
          _messages.add(AppStrings.purchasePending);
        case StorePurchaseStatus.canceled:
          _busyProduct = null;
        case StorePurchaseStatus.error:
          _busyProduct = null;
          _messages.add(AppStrings.purchaseFailed);
        case StorePurchaseStatus.purchased:
        case StorePurchaseStatus.restored:
          // Needs a signed-in user for the server; otherwise leave it with
          // Play and deliver after login (restore()).
          if (uid() != null) await _deliver(p);
      }
    }
    notifyListeners();
  }

  Future<void> _deliver(StorePurchase p) async {
    final consumable = BillingProducts.isConsumable(p.productId);
    try {
      final me = await verify(p.productId, p.token);
      await onGranted(me);
      await backend.finish(p, consumable: consumable);
      if (p.status == StorePurchaseStatus.purchased) {
        _messages.add(
          consumable ? AppStrings.topUpDone : AppStrings.subscribeDone,
        );
      }
    } on ApiException catch (e) {
      // Not finished on purpose: Play keeps the purchase and we retry on next
      // launch (Google refunds it after 3 days if it never gets acknowledged).
      _messages.add(
        e.statusCode == 503
            ? AppStrings.purchaseServerSoon
            : AppStrings.purchaseVerifyFailed,
      );
    } on Object {
      _messages.add(AppStrings.purchaseVerifyFailed);
    } finally {
      _busyProduct = null;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _messages.close();
    super.dispose();
  }
}
