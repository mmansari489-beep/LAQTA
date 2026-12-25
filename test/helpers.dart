import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laqta/services/ad_service.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/history_service.dart';
import 'package:laqta/services/image_service.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/services/account_api.dart';
import 'package:laqta/services/auth_service.dart';
import 'package:laqta/services/billing_service.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:laqta/services/credit_service.dart';
import 'package:laqta/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1x1 transparent PNG.
final tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class FakeImageService implements ImageService {
  FakeImageService({this.photo});
  PickedPhoto? photo;
  ImageSource? lastSource;

  @override
  Future<PickedVideo?> pickVideo(ImageSource source) async {
    lastSource = source;
    return null;
  }

  @override
  Future<PickedPhoto?> pick(
    ImageSource source, {
    double side = ImageService.maxSide,
  }) async {
    lastSource = source;
    return photo ??
        PickedPhoto(
          bytes: Uint8List.fromList(tinyPng),
          path: '/tmp/x.png',
          mimeType: 'image/png',
        );
  }
}

Map<String, dynamic> adJson({
  String title = 'يد سوني أصلية',
  int? price = 180,
}) => {
  'title': title,
  'description': 'للبيع يد سوني أصلية نظيفة',
  'hashtags': ['حراج', 'سوني'],
  'suggested_price': price,
  'best_time': 'اليوم 6–9 مساءً',
  'platform': 'haraj',
  'source': 'gemini',
};

/// Builds services backed by a mock HTTP handler and in-memory prefs.
Future<(AppServices, List<http.Request>)> testServices({
  http.Response Function(http.Request)? handler,
  DateTime Function()? clock,
  Map<String, Object> initialPrefs = const {},
  bool onboarded = true,
  // Past the login screen as a guest by default (older tests start on Home).
  bool guest = true,
  AuthBackend auth = const NoAuthBackend(),
  BillingBackend billing = const NoBillingBackend(),
}) async {
  SharedPreferences.setMockInitialValues({
    if (onboarded) 'onboarding_done': true,
    if (onboarded && guest) 'auth_guest': true,
    ...initialPrefs,
  });
  final prefs = await SharedPreferences.getInstance();
  final requests = <http.Request>[];
  final client = MockClient((req) async {
    requests.add(req);
    return (handler ??
        (_) => http.Response.bytes(
          utf8.encode(jsonEncode(adJson())),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ))(req);
  });
  final settings = SettingsService(prefs);
  final authService = AuthService(prefs, backend: auth);
  final credits = CreditService(prefs, clock: clock);
  final api = ApiClient(
    httpClient: client,
    baseUrlProvider: () => 'http://test',
    tokenProvider: authService.idToken,
    onCredits: credits.applyServer,
  );
  final account = AccountApi(api);
  final billingService = BillingService(
    backend: billing,
    verify: (id, token) =>
        account.verifyPurchase(productId: id, purchaseToken: token),
    uid: () => authService.isSignedIn ? authService.user?.uid : null,
    onGranted: credits.applyServer,
  );
  await billingService.init();
  return (
    AppServices(
      settings: settings,
      ads: AdService(api),
      credits: credits,
      history: HistoryService(prefs, thumbnailer: (_) async => null),
      images: FakeImageService(),
      profile: ProfileService(prefs),
      auth: authService,
      account: account,
      billing: billingService,
    ),
    requests,
  );
}

/// Firebase stand-in: SMS code 123456, Google always works, guests are
/// anonymous users that get LINKED (same uid) when they sign in.
class FakeAuthBackend implements AuthBackend {
  FakeAuthBackend({this.available = true});

  @override
  final bool available;
  AppUser? current;
  String? lastPhone;
  int smsSent = 0;
  bool linked = false;

  @override
  AppUser? get currentUser => current;

  @override
  Future<String?> idToken({bool forceRefresh = false}) async =>
      current == null ? null : 'id-${current!.uid}';

  @override
  Future<AppUser?> signInAnonymously() async =>
      current = const AppUser(uid: 'anon-1', isAnonymous: true);

  @override
  Future<PhoneStart> startPhone(String e164, {int? resendToken}) async {
    lastPhone = e164;
    smsSent++;
    return const PhoneStart(verificationId: 'vid-1', resendToken: 7);
  }

  AppUser _signIn({String? phone, String? email}) {
    final guest = current != null && current!.isAnonymous;
    linked = guest;
    return current = AppUser(
      uid: guest
          ? current!.uid
          : (phone != null ? 'phone-user' : 'google-user'),
      phone: phone,
      email: email,
    );
  }

  @override
  Future<AppUser> confirmPhone(String verificationId, String code) async {
    if (code != '123456') throw const AuthFailure(AppStrings.errOtpInvalid);
    return _signIn(phone: lastPhone);
  }

  @override
  Future<AppUser> signInWithGoogle() async =>
      _signIn(email: 'ahmed@example.com');

  @override
  Future<AppUser> signInWithEmail(String email, String password) async =>
      _signIn(email: email);

  @override
  Future<AppUser> signUpWithEmail(String email, String password) async =>
      _signIn(email: email);

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async => current = null;

  int deleted = 0;
  @override
  Future<bool> deleteUser() async {
    if (current != null) deleted++;
    current = null;
    return true;
  }
}

class FakeBillingBackend implements BillingBackend {
  FakeBillingBackend({this.available = true, Set<String>? products})
    : _ids = products ?? BillingProducts.all;

  final bool available;
  final Set<String> _ids;
  final controller = StreamController<List<StorePurchase>>.broadcast();
  final bought = <(String, bool, String)>[];
  final finished = <String>[];
  int restores = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> query(Set<String> ids) async => [
    for (final id in ids.intersection(_ids))
      StoreProduct(id: id, price: 'SAR 19.00'),
  ];

  @override
  Stream<List<StorePurchase>> get purchases => controller.stream;

  @override
  Future<bool> buy(
    StoreProduct product, {
    required bool consumable,
    required String accountId,
  }) async {
    bought.add((product.id, consumable, accountId));
    return true;
  }

  @override
  Future<void> finish(
    StorePurchase purchase, {
    required bool consumable,
  }) async => finished.add(purchase.productId);

  @override
  Future<void> restore({String? accountId}) async => restores++;
}
