import 'package:laqta/services/api_client.dart';

/// `/v1/me` and `/v1/billing/verify` on the Laqta proxy.
class AccountApi {
  AccountApi(this._api);
  final ApiClient _api;

  /// `{authenticated, ledger, plan, balance, resetAt, …}`.
  Future<Map<String, dynamic>> me() => _api.getJson('/v1/me');

  /// `DELETE /v1/me`: removes the account, credits and purchase mapping.
  Future<Map<String, dynamic>> deleteMe() => _api.deleteJson('/v1/me');

  /// Server validates with Google Play, grants, and answers like [me].
  Future<Map<String, dynamic>> verifyPurchase({
    required String productId,
    required String purchaseToken,
  }) => _api.postJson('/v1/billing/verify', {
    'productId': productId,
    'purchaseToken': purchaseToken,
    'source': 'google_play',
  });
}
