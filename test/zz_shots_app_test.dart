// Screenshot renderer for the README / reports. Opt-in:
//   LAQTA_SHOTS=1 flutter test test/zz_shots_app_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:async';

import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/features/snap_post/ready_post_page.dart';
import 'package:laqta/main.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _out = '/workspace/laqta-shots-navy';

Future<void> _loadFonts() async {
  Future<void> load(String family, String path) async {
    final bytes = File(path).readAsBytesSync();
    await (FontLoader(family)..addFont(
          Future.value(ByteData.sublistView(Uint8List.fromList(bytes))),
        ))
        .load();
  }

  await load('Cairo', 'assets/fonts/Cairo.ttf');
  await load(
    'MaterialIcons',
    '/home/box/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
}

Future<void> _pumpApp(
  WidgetTester tester,
  AppServices services, {
  double height = 852,
}) async {
  await _loadFonts();
  tester.view.devicePixelRatio = 2.0;
  tester.view.physicalSize = Size(393 * 2, height * 2);
  tester.view.padding = const FakeViewPadding(top: 94, bottom: 48);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: const Key('shot'),
      child: LaqtaApp(services: services),
    ),
  );
  await tester.runAsync(() async {
    final ctx = tester.element(find.byType(MaterialApp));
    await precacheImage(const AssetImage('assets/brand/logo-icon.png'), ctx);
  });
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

NavigatorState _nav(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

Future<void> _save(WidgetTester tester, String name) async {
  final boundary = tester.renderObject(
    find.byKey(const Key('shot')),
  ) as RenderRepaintBoundary;
  late ui.Image image;
  late ByteData? bytes;
  await tester.runAsync(() async {
    image = await boundary.toImage(pixelRatio: 2.0);
    bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  });
  final f = File('$_out/$name');
  f.parent.createSync(recursive: true);
  f.writeAsBytesSync(bytes!.buffer.asUint8List());
  // ignore: avoid_print
  print(
    'wrote ${f.path} ${f.lengthSync()} bytes ${image.width}x${image.height}',
  );
}

Future<Uint8List> _photo(WidgetTester tester) async {
  final bytes = File('assets/demo/controller-hero.jpg').readAsBytesSync();
  await tester.runAsync(() async {
    final ctx = tester.element(find.byType(MaterialApp));
    await precacheImage(MemoryImage(bytes), ctx);
  });
  return bytes;
}

const _shop = ShopProfile(
  name: 'بقالة النخيل',
  city: 'جدة',
  phone: '0500000000',
  activity: 'بقالة',
);

const _ad = GeneratedAd(
  title: 'يد سوني أصلية بحالة الوكالة',
  description: 'يد بلايستيشن أصلية نظيفة جداً، شغالة 100% وبدون أي خدوش. جاهزة للاستخدام من الحين.',
  hashtags: ['حراج', 'بلايستيشن', 'جدة'],
  suggestedPrice: 180,
  bestTime: 'الليلة بعد العشاء',
);

void main() {
  final enabled = Platform.environment['LAQTA_SHOTS'] == '1';

  testWidgets('onboarding 1', (tester) async {
    final (services, _) = await testServices(onboarded: false);
    await _pumpApp(tester, services);
    await _save(tester, '06-onboarding-1.png');
    await tester.tap(find.text('التالي'));
    await _settle(tester);
    await _save(tester, '06-onboarding-2.png');
    await tester.tap(find.text('التالي'));
    await _settle(tester);
    await _save(tester, '06-onboarding-3.png');
  }, skip: !enabled);

  testWidgets('profile', (tester) async {
    final (services, _) = await testServices();
    await _pumpApp(tester, services, height: 1100);
    unawaited(_nav(tester).pushNamed(AppRoutes.profileSetup));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'بقالة النخيل');
    await tester.enterText(find.byType(TextField).at(1), 'جدة');
    await tester.enterText(find.byType(TextField).at(2), '0500000000');
    await tester.pump();
    await tester.tap(find.text('بقالة وتموينات'));
    await _settle(tester);
    await _save(tester, '07-profile.png');
  }, skip: !enabled);

  testWidgets('home', (tester) async {
    final (services, _) = await testServices();
    await services.profile.save(_shop);
    await services.history.add(platform: 'haraj', tone: 'saudi', ad: _ad);
    await _pumpApp(tester, services, height: 1000);
    await _save(tester, '01-home.png');
  }, skip: !enabled);

  testWidgets('home empty', (tester) async {
    final (services, _) = await testServices();
    await _pumpApp(tester, services, height: 1000);
    await _save(tester, '01-home-empty.png');
  }, skip: !enabled);

  for (final (kind, platform, file) in [
    ('instagram', 'haraj', '03-post-preview.png'),
    ('snap', 'snap', '03-post-preview-snap.png'),
    ('tiktok', 'tiktok', '03-post-preview-tiktok.png'),
  ]) {
    testWidgets('post $kind', (tester) async {
      final (services, _) = await testServices();
      await services.profile.save(_shop);
      await services.credits.setPlan(PlanTier.pro);
      await _pumpApp(tester, services, height: 1500);
      final photo = await _photo(tester);
      unawaited(
        _nav(tester).pushNamed(
          AppRoutes.post,
          arguments: ReadyPostArgs(
            ad: _ad,
            platform: platform,
            tone: 'saudi',
            imageBytes: photo,
          ),
        ),
      );
      await _settle(tester);
      await _save(tester, file);
    }, skip: !enabled);
  }

  testWidgets('account', (tester) async {
    final (services, _) = await testServices();
    await services.profile.save(_shop);
    await services.credits.setPlan(PlanTier.pro);
    await _pumpApp(tester, services);
    await tester.tap(find.text('حسابي'));
    await _settle(tester);
    await _save(tester, '08-account.png');
  }, skip: !enabled);

  testWidgets('login', (tester) async {
    final (services, _) = await testServices(
      guest: false,
      auth: FakeAuthBackend(),
    );
    await _pumpApp(tester, services);
    await _save(tester, '09-login.png');
    await tester.enterText(find.byType(TextField), '0512345678');
    await tester.tap(find.text('أرسل الرمز'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), '1234');
    await _settle(tester);
    await _save(tester, '09-login-otp.png');
  }, skip: !enabled);

  testWidgets('login without firebase', (tester) async {
    final (services, _) = await testServices(guest: false);
    await _pumpApp(tester, services);
    await _save(tester, '09-login-no-firebase.png');
  }, skip: !enabled);
}
