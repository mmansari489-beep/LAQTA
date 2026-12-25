import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart'
    show ReplacementMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:laqta/services/billing_service.dart';

/// Google Play Billing via the in_app_purchase plugin (adds the BILLING
/// permission through the Play Billing library manifest).
class InAppPurchaseBackend implements BillingBackend {
  InAppPurchaseBackend({InAppPurchase? iap})
    : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  final Map<String, GooglePlayPurchaseDetails> _activeSubs = {};

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<List<StoreProduct>> query(Set<String> ids) async {
    final res = await _iap.queryProductDetails(ids);
    return [
      for (final p in res.productDetails)
        StoreProduct(id: p.id, price: p.price, raw: p),
    ];
  }

  @override
  Stream<List<StorePurchase>> get purchases => _iap.purchaseStream.map(
    (list) => [
      for (final p in list)
        if (_track(p))
          StorePurchase(
            productId: p.productID,
            token: p.verificationData.serverVerificationData,
            status: switch (p.status) {
              PurchaseStatus.pending => StorePurchaseStatus.pending,
              PurchaseStatus.purchased => StorePurchaseStatus.purchased,
              PurchaseStatus.restored => StorePurchaseStatus.restored,
              PurchaseStatus.error => StorePurchaseStatus.error,
              PurchaseStatus.canceled => StorePurchaseStatus.canceled,
            },
            raw: p,
          ),
    ],
  );

  /// Remember active subscriptions so a plan change replaces the old one.
  bool _track(PurchaseDetails p) {
    if (p is GooglePlayPurchaseDetails &&
        (p.status == PurchaseStatus.purchased ||
            p.status == PurchaseStatus.restored) &&
        BillingProducts.subscriptions.contains(p.productID)) {
      _activeSubs
        ..clear()
        ..[p.productID] = p;
    }
    return true;
  }

  @override
  Future<bool> buy(
    StoreProduct product, {
    required bool consumable,
    required String accountId,
  }) {
    final details = product.raw! as ProductDetails;
    if (consumable) {
      return _iap.buyConsumable(
        purchaseParam: PurchaseParam(
          productDetails: details,
          applicationUserName: accountId,
        ),
        // Consume only after the server granted the credits.
        autoConsume: false,
      );
    }
    final old = _activeSubs.values
        .where((p) => p.productID != product.id)
        .firstOrNull;
    return _iap.buyNonConsumable(
      purchaseParam: GooglePlayPurchaseParam(
        productDetails: details,
        applicationUserName: accountId,
        changeSubscriptionParam: old == null
            ? null
            : ChangeSubscriptionParam(
                oldPurchaseDetails: old,
                replacementMode: ReplacementMode.withTimeProration,
              ),
      ),
    );
  }

  @override
  Future<void> finish(
    StorePurchase purchase, {
    required bool consumable,
  }) async {
    final p = purchase.raw;
    if (p is! PurchaseDetails) return;
    if (consumable) {
      await _iap
          .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
          .consumePurchase(p);
    } else if (p.pendingCompletePurchase) {
      await _iap.completePurchase(p);
    }
  }

  @override
  Future<void> restore({String? accountId}) =>
      _iap.restorePurchases(applicationUserName: accountId);
}
