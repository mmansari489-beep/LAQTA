import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/main.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/auth_service.dart';
import 'package:laqta/services/billing_service.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> boot(WidgetTester tester, AppServices services) async {
  await tester.binding.setSurfaceSize(const Size(420, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(LaqtaApp(services: services));
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Fake proxy with a server ledger: /v1/me, generate (deducts) and billing.
http.Response Function(http.Request) ledgerProxy({
  int balance = 15,
  String plan = 'free',
}) {
  var bal = balance;
  var p = plan;
  http.Response json(int code, Object body) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    code,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
  Map<String, Object> me() => {
    'authenticated': true,
    'ledger': true,
    'plan': p,
    'balance': bal,
    'resetAt': '2026-12-08T21:00:00.000Z',
  };
  return (req) {
    if (req.headers['Authorization'] == null) {
      return json(200, {'authenticated': false, 'ledger': false});
    }
    switch (req.url.path) {
      case '/v1/me':
        return json(200, me());
      case '/v1/ads/generate':
        if (bal < 5) return json(402, {'error': 'insufficient_credits'});
        bal -= 5;
        return json(200, {
          ...adJson(),
          'credits': {'plan': p, 'balance': bal, 'resetAt': me()['resetAt']},
        });
      case '/v1/billing/verify':
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body['productId'] == 'laqta_topup_100') {
          bal += 100;
        } else {
          p = (body['productId'] as String).split('_')[1];
          bal = 300;
        }
        return json(200, me());
    }
    return json(404, {'error': 'not_found'});
  };
}

void main() {
  group('Saudi phone numbers', () {
    test('normalise to E.164', () {
      expect(normalizeSaudiPhone('0512345678'), '+966512345678');
      expect(normalizeSaudiPhone('512345678'), '+966512345678');
      expect(normalizeSaudiPhone('+966 51 234 5678'), '+966512345678');
      expect(normalizeSaudiPhone('00966512345678'), '+966512345678');
      expect(normalizeSaudiPhone('٠٥١٢٣٤٥٦٧٨'), '+966512345678');
      expect(normalizeSaudiPhone('+201001234567'), '+201001234567');
      expect(normalizeSaudiPhone('0112345678'), isNull);
      expect(normalizeSaudiPhone('+96611'), isNull);
      expect(normalizeSaudiPhone('abc'), isNull);
    });
  });

  group('login gate', () {
    testWidgets('after onboarding comes login; guest goes on and stays', (
      tester,
    ) async {
      final (services, reqs) = await testServices(onboarded: false);
      await boot(tester, services);
      await tapText(tester, AppStrings.skip); // intro
      expect(find.text(AppStrings.loginTitle), findsOneWidget);
      expect(find.text(AppStrings.googleSignIn), findsOneWidget);
      expect(find.text(AppStrings.sendCode), findsOneWidget);
      expect(services.auth.needsLogin, isTrue);

      await tapText(tester, AppStrings.tryAsGuest);
      expect(services.auth.isGuest, isTrue);
      expect(find.text(AppStrings.profileSetupTitle), findsWidgets);

      // Relaunch: guests are not asked again.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(LaqtaApp(services: services));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.loginTitle), findsNothing);
      expect(find.text(AppStrings.snapAndPost), findsOneWidget);
      expect(reqs, isEmpty);
    });

    testWidgets('onboarded but never chose → app opens on login', (
      tester,
    ) async {
      final (services, _) = await testServices(guest: false);
      await boot(tester, services);
      expect(find.text(AppStrings.loginTitle), findsOneWidget);
    });

    testWidgets('no Firebase yet: login explains, guest still works', (
      tester,
    ) async {
      final (services, _) = await testServices(guest: false);
      await boot(tester, services);
      expect(find.text(AppStrings.loginNotReady), findsOneWidget);
      await tapText(tester, AppStrings.googleSignIn);
      expect(find.text(AppStrings.loginNotReady), findsNWidgets(2));
      expect(services.auth.needsLogin, isTrue);
      await tapText(tester, AppStrings.tryAsGuest);
      expect(services.auth.isGuest, isTrue);
    });
  });

  group('guest mode', () {
    testWidgets('keeps local free credits and sends no token', (tester) async {
      final (services, reqs) = await testServices();
      await boot(tester, services);
      expect(find.text('رصيدك: 15 نقطة'), findsOneWidget);
      await tapText(tester, AppStrings.snapAndPost);
      await tapText(tester, AppStrings.fromGallery);
      await tapText(tester, AppStrings.generateAd);
      expect(reqs.single.headers.containsKey('Authorization'), isFalse);
      expect(services.credits.serverManaged, isFalse);
      expect(services.credits.balance, 10);
    });

    testWidgets('Firebase guest is anonymous, then LINKED on phone login', (
      tester,
    ) async {
      final fake = FakeAuthBackend();
      final (services, _) = await testServices(guest: false, auth: fake);
      await boot(tester, services);
      await tapText(tester, AppStrings.tryAsGuest);
      expect(fake.current?.isAnonymous, isTrue);
      expect(services.auth.isGuest, isTrue);
      await tapText(tester, AppStrings.skip); // profile prompt

      await tapText(tester, AppStrings.navAccount);
      expect(find.text(AppStrings.guestMode), findsOneWidget);
      await tapText(tester, AppStrings.signIn);
      expect(find.text(AppStrings.tryAsGuest), findsNothing);
      await tester.enterText(find.byType(TextField), '0512345678');
      await tapText(tester, AppStrings.sendCode);
      await tester.enterText(find.byType(TextField), '123456');
      await tapText(tester, AppStrings.confirmCode);

      expect(fake.linked, isTrue);
      expect(services.auth.user?.uid, 'anon-1', reason: 'same account');
      expect(services.auth.isSignedIn, isTrue);
      expect(find.text(AppStrings.signedInAs), findsOneWidget);
      expect(find.text('+966512345678'), findsOneWidget);
    });
  });

  group('phone + Google login', () {
    testWidgets('phone OTP: wrong code → error, right code → in', (
      tester,
    ) async {
      final fake = FakeAuthBackend();
      final (services, reqs) = await testServices(
        guest: false,
        auth: fake,
        handler: ledgerProxy(balance: 300, plan: 'pro'),
      );
      await boot(tester, services);
      await tester.enterText(find.byType(TextField), '0112');
      await tapText(tester, AppStrings.sendCode);
      expect(find.text(AppStrings.errPhoneInvalid), findsOneWidget);
      expect(fake.smsSent, 0);

      await tester.enterText(find.byType(TextField), '05 1234 5678');
      await tapText(tester, AppStrings.sendCode);
      expect(fake.lastPhone, '+966512345678');
      expect(find.text(AppStrings.otpSentTo), findsOneWidget);

      await tester.enterText(find.byType(TextField), '000000');
      await tapText(tester, AppStrings.confirmCode);
      expect(find.text(AppStrings.errOtpInvalid), findsOneWidget);
      expect(services.auth.isSignedIn, isFalse);

      await tester.enterText(find.byType(TextField), '123456');
      await tapText(tester, AppStrings.confirmCode);
      expect(services.auth.isSignedIn, isTrue);
      expect(find.text(AppStrings.profileSetupTitle), findsWidgets);

      // The server ledger is now the source of truth.
      final meReq = reqs.firstWhere((r) => r.url.path == '/v1/me');
      expect(meReq.headers['Authorization'], 'Bearer id-phone-user');
      expect(services.credits.serverManaged, isTrue);
      expect(services.credits.plan, PlanTier.pro);
      expect(services.credits.balance, 300);
    });

    testWidgets('Google sign-in', (tester) async {
      final fake = FakeAuthBackend();
      final (services, _) = await testServices(guest: false, auth: fake);
      await boot(tester, services);
      await tapText(tester, AppStrings.googleSignIn);
      expect(services.auth.isSignedIn, isTrue);
      expect(services.auth.user?.email, 'ahmed@example.com');
    });

    testWidgets('signed in: Bearer on generate, server balance shown, '
        '402 → out-of-credits dialog', (tester) async {
      final fake = FakeAuthBackend()
        ..current = const AppUser(uid: 'u1', phone: '+966500000000');
      final (services, reqs) = await testServices(
        guest: false,
        auth: fake,
        handler: ledgerProxy(balance: 7),
      );
      await services.refreshAccount();
      await boot(tester, services);
      expect(find.text('رصيدك: 7 نقاط'), findsOneWidget);

      await tapText(tester, AppStrings.snapAndPost);
      await tapText(tester, AppStrings.fromGallery);
      await tapText(tester, AppStrings.generateAd);
      final gen = reqs.lastWhere((r) => r.url.path == '/v1/ads/generate');
      expect(gen.headers['Authorization'], 'Bearer id-u1');
      expect(services.credits.balance, 2, reason: 'server deducted 5');

      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      await tapText(tester, AppStrings.generateAd);
      expect(find.text(AppStrings.limitTitle), findsOneWidget);
      expect(services.credits.balance, 2);
    });

    testWidgets('sign out from حسابي goes back to login', (tester) async {
      final fake = FakeAuthBackend()..current = const AppUser(uid: 'u1');
      final (services, _) = await testServices(guest: false, auth: fake);
      await boot(tester, services);
      await tapText(tester, AppStrings.navAccount);
      await tapText(tester, AppStrings.signOut);
      expect(find.text(AppStrings.loginTitle), findsOneWidget);
      expect(services.auth.needsLogin, isTrue);
      expect(services.credits.serverManaged, isFalse);
    });
  });

  group('Google Play billing', () {
    testWidgets('subscribe → Play → server verify → plan applied', (
      tester,
    ) async {
      final fake = FakeAuthBackend()..current = const AppUser(uid: 'u1');
      final store = FakeBillingBackend();
      final (services, reqs) = await testServices(
        guest: false,
        auth: fake,
        billing: store,
        handler: ledgerProxy(),
      );
      await boot(tester, services);
      await tester.binding.setSurfaceSize(const Size(420, 4000));
      await tester.pumpAndSettle();
      await tapText(tester, 'رصيدك: 15 نقطة');
      await tester.tap(find.text(AppStrings.subscribeNow).first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(services.billing.busyProduct, 'laqta_pro_monthly');
      final (id, consumable, account) = store.bought.single;
      expect(id, 'laqta_pro_monthly');
      expect(consumable, isFalse);
      expect(account, BillingService.accountHash('u1'));

      store.controller.add(const [
        StorePurchase(
          productId: 'laqta_pro_monthly',
          token: 'play-token-1',
          status: StorePurchaseStatus.purchased,
        ),
      ]);
      await tester.pumpAndSettle();
      final verify = reqs.lastWhere((r) => r.url.path == '/v1/billing/verify');
      expect(verify.headers['Authorization'], 'Bearer id-u1');
      expect(jsonDecode(verify.body), {
        'productId': 'laqta_pro_monthly',
        'purchaseToken': 'play-token-1',
        'source': 'google_play',
      });
      expect(services.credits.plan, PlanTier.pro);
      expect(services.credits.balance, 300);
      expect(store.finished, ['laqta_pro_monthly']);
      expect(find.text(AppStrings.subscribeDone), findsOneWidget);
    });

    testWidgets('yearly toggle buys the yearly ID; top-up is consumable', (
      tester,
    ) async {
      final fake = FakeAuthBackend()..current = const AppUser(uid: 'u1');
      final store = FakeBillingBackend();
      final (services, _) = await testServices(
        guest: false,
        auth: fake,
        billing: store,
        handler: ledgerProxy(),
      );
      await boot(tester, services);
      await tester.binding.setSurfaceSize(const Size(420, 4000));
      await tester.pumpAndSettle();
      await tapText(tester, 'رصيدك: 15 نقطة');
      await tapText(tester, AppStrings.billingYearly);
      await tester.tap(find.text(AppStrings.subscribeNow).last);
      await tester.pump(const Duration(milliseconds: 100));
      // The user closes the Play sheet.
      store.controller.add(const [
        StorePurchase(
          productId: 'laqta_business_yearly',
          token: '',
          status: StorePurchaseStatus.canceled,
        ),
      ]);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(AppStrings.topUpNow));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.topUpNow));
      await tester.pump(const Duration(milliseconds: 100));
      expect(store.bought.map((b) => (b.$1, b.$2)), [
        ('laqta_business_yearly', false),
        ('laqta_topup_100', true),
      ]);
    });

    testWidgets('guest must sign in before buying', (tester) async {
      final store = FakeBillingBackend();
      final (services, _) = await testServices(
        auth: FakeAuthBackend(),
        billing: store,
      );
      await boot(tester, services);
      await tester.binding.setSurfaceSize(const Size(420, 4000));
      await tester.pumpAndSettle();
      await tapText(tester, 'رصيدك: 15 نقطة');
      await tester.tap(find.text(AppStrings.subscribeNow).first);
      await tester.pumpAndSettle();
      expect(store.bought, isEmpty);
      expect(find.text(AppStrings.loginTitle), findsOneWidget);
    });

    testWidgets('no Play Store / products → «قريباً»', (tester) async {
      final fake = FakeAuthBackend()..current = const AppUser(uid: 'u1');
      final store = FakeBillingBackend(available: false);
      final (services, _) = await testServices(
        guest: false,
        auth: fake,
        billing: store,
      );
      await boot(tester, services);
      await tester.binding.setSurfaceSize(const Size(420, 4000));
      await tester.pumpAndSettle();
      await tapText(tester, 'رصيدك: 15 نقطة');
      await tester.tap(find.text(AppStrings.subscribeNow).first);
      await tester.pumpAndSettle();
      expect(store.bought, isEmpty);
      expect(find.text(AppStrings.subscribeSoon), findsOneWidget);
    });

    testWidgets('server not ready → purchase kept with Play (not finished)', (
      tester,
    ) async {
      final fake = FakeAuthBackend()..current = const AppUser(uid: 'u1');
      final store = FakeBillingBackend();
      final (services, _) = await testServices(
        guest: false,
        auth: fake,
        billing: store,
        handler: (req) => req.url.path == '/v1/billing/verify'
            ? http.Response('{"error":"billing_not_configured"}', 503)
            : http.Response('{"authenticated":true,"ledger":false}', 200),
      );
      await boot(tester, services);
      store.controller.add(const [
        StorePurchase(
          productId: 'laqta_topup_100',
          token: 't',
          status: StorePurchaseStatus.purchased,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(store.finished, isEmpty);
      expect(find.text(AppStrings.purchaseServerSoon), findsOneWidget);
    });
  });
}
