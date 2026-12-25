import 'dart:async';

import 'package:laqta/services/account_api.dart';
import 'package:laqta/services/ad_service.dart';
import 'package:laqta/services/auth_service.dart';
import 'package:laqta/services/billing_service.dart';
import 'package:laqta/services/firebase_auth_backend.dart';
import 'package:laqta/services/play_billing_backend.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/history_service.dart';
import 'package:laqta/services/image_service.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:laqta/services/cloud_sync.dart';
import 'package:laqta/services/credit_service.dart';
import 'package:laqta/services/settings_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Plain service holder (no DI framework — keeps the app light).
class AppServices {
  AppServices({
    required this.settings,
    required this.ads,
    required this.credits,
    required this.history,
    required this.images,
    required this.profile,
    required this.auth,
    required this.account,
    required this.billing,
    this.cloud,
  }) {
    // Sign-in / sign-out → sync the server ledger and pending purchases.
    auth.addListener(() {
      unawaited(refreshAccount());
      unawaited(billing.restore());
    });
    // Purchase results can arrive on any screen (Play sheet, restore on launch).
    billing.messages.listen((msg) {
      messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    });
  }

  /// App-wide snackbars (used for purchase results).
  final messenger = GlobalKey<ScaffoldMessengerState>();

  final SettingsService settings;
  final AdService ads;
  final CreditService credits;
  final HistoryService history;
  final ImageService images;
  final ProfileService profile;
  final AuthService auth;
  final AccountApi account;
  final BillingService billing;
  CloudSync? cloud;

  /// `GET /v1/me`: when the proxy owns the ledger, mirror its plan + balance;
  /// otherwise (guest without Firebase, dev proxy) keep counting locally.
  Future<void> refreshAccount() async {
    if (auth.user == null) {
      await credits.clearServer();
      return;
    }
    try {
      final me = await account.me();
      if (me['ledger'] == true) {
        await credits.applyServer(me);
      } else {
        await credits.clearServer();
      }
    } on Object {
      // Offline: keep the last known numbers.
    }
  }

  static Future<AppServices> create() async {
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsService(prefs);
    // Firebase only starts when google-services.json was built in.
    final firebase = await initFirebase();
    final auth = AuthService(
      prefs,
      backend: firebase ? FirebaseAuthBackend() : const NoAuthBackend(),
    );
    final credits = CreditService(prefs);
    await credits.applyOwnerGrant();
    final api = ApiClient(
      baseUrlProvider: () => settings.baseUrl,
      tokenProvider: auth.idToken,
      onCredits: credits.applyServer,
    );
    final account = AccountApi(api);
    final billing = BillingService(
      backend: InAppPurchaseBackend(),
      verify: (id, token) =>
          account.verifyPurchase(productId: id, purchaseToken: token),
      uid: () => auth.isSignedIn ? auth.user?.uid : null,
      onGranted: credits.applyServer,
    );
    final services = AppServices(
      settings: settings,
      ads: AdService(api),
      credits: credits,
      history: HistoryService(prefs),
      images: ImageService(),
      profile: ProfileService(prefs),
      auth: auth,
      account: account,
      billing: billing,
    );
    unawaited(billing.init().then((_) => billing.restore()));
    unawaited(services.refreshAccount());
    if (firebase) {
      final cloud = CloudSync(
        auth: auth,
        history: services.history,
        profile: services.profile,
        settings: settings,
      );
      services.cloud = cloud;
      cloud.start();
    }
    return services;
  }
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing above this context');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}
