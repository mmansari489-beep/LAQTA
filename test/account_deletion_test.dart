import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/main.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/auth_service.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<void> boot(WidgetTester tester, AppServices services) async {
  await tester.binding.setSurfaceSize(const Size(420, 1100));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(LaqtaApp(services: services));
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.last);
  await tester.pumpAndSettle();
  await tester.tap(f.last);
  await tester.pumpAndSettle();
}

const _shop = ShopProfile(name: 'بقالة النخيل', city: 'جدة', phone: '0500000000');
const _ad = GeneratedAd(
  title: 'يد سوني',
  description: 'وصف',
  hashtags: ['حراج'],
  suggestedPrice: 100,
  bestTime: 'الليلة',
);

Future<void> fillData(AppServices s) async {
  await s.profile.save(_shop);
  await s.history.add(platform: 'haraj', tone: 'saudi', ad: _ad);
  await s.credits.consume(2);
}

http.Response _json(int code, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  code,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  testWidgets('signed in: حسابي shows «حذف الحساب», confirm deletes server + local', (
    tester,
  ) async {
    final fake = FakeAuthBackend()
      ..current = const AppUser(uid: 'u1', phone: '+966500000000');
    final (services, requests) = await testServices(
      guest: false,
      auth: fake,
      handler: (req) => req.method == 'DELETE'
          ? _json(200, {'deleted': true})
          : _json(200, {
              'authenticated': true,
              'ledger': true,
              'plan': 'free',
              'balance': 15,
              'resetAt': '2026-12-08T21:00:00.000Z',
            }),
    );
    await fillData(services);
    await boot(tester, services);
    await tapText(tester, AppStrings.navAccount);
    expect(find.text(AppStrings.deleteAccount), findsOneWidget);
    expect(find.text(AppStrings.deleteMyData), findsNothing);

    await tapText(tester, AppStrings.deleteAccount);
    expect(find.text(AppStrings.deleteAccountBody), findsOneWidget);
    expect(find.text(AppStrings.deleteSubscriptionNote), findsOneWidget);

    // Cancel keeps everything.
    await tapText(tester, AppStrings.deleteCancel);
    expect(services.history.items, isNotEmpty);
    expect(requests.where((r) => r.method == 'DELETE'), isEmpty);

    await tapText(tester, AppStrings.deleteAccount);
    await tapText(tester, AppStrings.deleteConfirm);
    final dels = requests.where((r) => r.method == 'DELETE').toList();
    expect(dels, hasLength(1));
    expect(dels.single.url.path, '/v1/me');
    expect(dels.single.headers['Authorization'], 'Bearer id-u1');
    expect(services.history.items, isEmpty);
    expect(services.profile.profile.isEmpty, isTrue);
    expect(fake.deleted, 1);
    expect(services.auth.needsLogin, isTrue);
    expect(find.text(AppStrings.loginTitle), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('history_v1'), isNull);
    expect(prefs.getString('shop_profile'), isNull);
  });

  testWidgets('signed in: server failure keeps the data and shows an error', (
    tester,
  ) async {
    final fake = FakeAuthBackend()..current = const AppUser(uid: 'u1');
    final (services, _) = await testServices(
      guest: false,
      auth: fake,
      handler: (req) => req.method == 'DELETE'
          ? _json(500, {'error': 'server_error'})
          : _json(200, {'authenticated': false, 'ledger': false}),
    );
    await fillData(services);
    await boot(tester, services);
    await tapText(tester, AppStrings.navAccount);
    await tapText(tester, AppStrings.deleteAccount);
    await tapText(tester, AppStrings.deleteConfirm);
    expect(find.text(AppStrings.deleteFailed), findsOneWidget);
    expect(services.history.items, isNotEmpty);
    expect(services.profile.profile.isEmpty, isFalse);
    expect(services.auth.isSignedIn, isTrue);
    expect(fake.deleted, 0);
  });

  testWidgets('guest: حسابي shows «حذف بياناتي» and clears local data', (
    tester,
  ) async {
    final (services, requests) = await testServices();
    await fillData(services);
    await boot(tester, services);
    await tapText(tester, AppStrings.navAccount);
    expect(find.text(AppStrings.deleteMyData), findsOneWidget);
    expect(find.text(AppStrings.deleteAccount), findsNothing);
    await tapText(tester, AppStrings.deleteMyData);
    expect(find.text(AppStrings.deleteMyDataBody), findsOneWidget);
    await tapText(tester, AppStrings.deleteConfirm);
    expect(requests.where((r) => r.method == 'DELETE'), isEmpty);
    expect(services.history.items, isEmpty);
    expect(services.profile.profile.isEmpty, isTrue);
    expect(services.auth.needsLogin, isTrue);
    expect(find.text(AppStrings.loginTitle), findsOneWidget);
  });

  testWidgets('Firebase guest (anonymous) also deletes its server record', (
    tester,
  ) async {
    final fake = FakeAuthBackend();
    final (services, requests) = await testServices(
      guest: false,
      auth: fake,
      handler: (req) => req.method == 'DELETE'
          ? _json(200, {'deleted': true})
          : _json(200, {'authenticated': false, 'ledger': false}),
    );
    await services.auth.continueAsGuest();
    expect(fake.current?.isAnonymous, isTrue);
    await fillData(services);
    await boot(tester, services);
    await tapText(tester, AppStrings.navAccount);
    await tapText(tester, AppStrings.deleteMyData);
    await tapText(tester, AppStrings.deleteConfirm);
    expect(requests.where((r) => r.method == 'DELETE'), hasLength(1));
    expect(fake.deleted, 1);
    expect(services.history.items, isEmpty);
  });
}
