import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/main.dart';
import 'package:laqta/services/app_services.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> boot(WidgetTester tester, AppServices services) async {
  await tester.binding.setSurfaceSize(const Size(420, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(LaqtaApp(services: services));
  await tester.pumpAndSettle();
}

Future<void> goToSnapAndPick(WidgetTester tester) async {
  await tester.tap(find.text(AppStrings.snapAndPost));
  await tester.pumpAndSettle();
  expect(find.text(AppStrings.whereToPost), findsOneWidget);
  await tester.tap(find.text(AppStrings.fromGallery));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home: empty history message + credit pill', (tester) async {
    final (services, _) = await testServices();
    await boot(tester, services);
    expect(find.text(AppStrings.snapAndPost), findsOneWidget);
    expect(find.text(AppStrings.noPostsTitle), findsOneWidget);
    expect(find.text('رصيدك: 15 نقطة'), findsOneWidget);
  });

  testWidgets(
    'snap → generate sends platform+tone, shows result, saves history, uses credits',
    (tester) async {
      final (services, reqs) = await testServices();
      await boot(tester, services);
      await goToSnapAndPick(tester);

      await tester.tap(find.text('تيك توك'));
      await tester.scrollUntilVisible(find.text(AppStrings.toneFunny), 200);
      await tester.tap(find.text(AppStrings.toneFunny));
      await tester.pump();
      await tester.tap(find.text(AppStrings.generateAd));
      await tester.pumpAndSettle();

      final body = jsonDecode(reqs.single.body) as Map<String, dynamic>;
      expect(body['platform'], 'tiktok');
      expect(body['tone'], 'funny');
      expect(body['imageBase64'], isNotEmpty);
      expect(body['plan'], 'free');
      expect(body.containsKey('shop'), isFalse);

      // Ready post screen
      expect(find.text(AppStrings.adReady), findsOneWidget);
      expect(find.textContaining('يد سوني أصلية'), findsWidgets);
      expect(find.text(aiLevelLabel(PlanTier.free)), findsOneWidget);
      expect(find.text('180 ${AppStrings.sar}'), findsOneWidget);

      expect(services.credits.balance, 10);
      expect(services.history.items, hasLength(1));
    },
  );

  testWidgets(
    'quick-edit chip re-calls the proxy with previous + instruction',
    (tester) async {
      final (services, reqs) = await testServices();
      await boot(tester, services);
      await goToSnapAndPick(tester);
      await tester.tap(find.text(AppStrings.generateAd));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text(AppStrings.shorter),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(AppStrings.shorter));
      await tester.pumpAndSettle();

      expect(reqs, hasLength(2));
      final body = jsonDecode(reqs.last.body) as Map<String, dynamic>;
      expect(body['instruction'], 'shorter');
      expect(body['plan'], 'free');
      expect((body['previous'] as Map)['title'], 'يد سوني أصلية');
      expect(services.credits.balance, 8, reason: 'photo ad 5 + quick edit 2');
    },
  );

  testWidgets('copy puts the ad text on the clipboard', (tester) async {
    final (services, _) = await testServices();
    await boot(tester, services);
    await goToSnapAndPick(tester);
    await tester.tap(find.text(AppStrings.generateAd));
    await tester.pumpAndSettle();

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await tester.tap(find.text(AppStrings.copyText));
    await tester.pump();
    expect(copied, contains('يد سوني أصلية'));
    expect(copied, contains('#حراج'));
    expect(find.text(AppStrings.copied), findsOneWidget);
  });

  testWidgets(
    'limit reached → friendly dialog pointing to Plans, no request sent',
    (tester) async {
      final now = DateTime.now();
      final (services, reqs) = await testServices(
        initialPrefs: {
          'credit_period': '${now.year}-${now.month}-${now.day}',
          'credit_balance': 0,
        },
      );
      await boot(tester, services);
      await goToSnapAndPick(tester);
      await tester.tap(find.text(AppStrings.generateAd));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.limitTitle), findsOneWidget);
      expect(find.text(AppStrings.limitSeeTopUp), findsOneWidget);
      expect(reqs, isEmpty);
      await tester.tap(find.text(AppStrings.limitSeePlans));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.plansHeadline), findsOneWidget);
    },
  );

  testWidgets('server error → Saudi message + retry, credits untouched', (
    tester,
  ) async {
    final (services, _) = await testServices(
      handler: (_) => http.Response('{}', 500),
    );
    await boot(tester, services);
    await goToSnapAndPick(tester);
    await tester.tap(find.text(AppStrings.generateAd));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text(AppStrings.errServer), 200);
    expect(find.text(AppStrings.errServer), findsOneWidget);
    expect(find.text(AppStrings.retry), findsOneWidget);
    expect(services.credits.balance, 15);
    expect(services.history.items, isEmpty);
  });

  testWidgets('generate without a photo asks to pick one', (tester) async {
    final (services, reqs) = await testServices();
    await boot(tester, services);
    await tester.tap(find.text(AppStrings.snapAndPost));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.generateAd));
    await tester.pump();
    expect(find.text(AppStrings.pickFirst), findsOneWidget);
    expect(reqs, isEmpty);
  });

  testWidgets('home shows saved history and reopens a post', (tester) async {
    final (services, _) = await testServices();
    await services.history.add(
      platform: 'haraj',
      tone: 'saudi',
      ad: const GeneratedAd(
        title: 'قطع كامري 2017',
        description: 'تشليح',
        hashtags: ['كامري'],
      ),
    );
    await boot(tester, services);
    expect(find.text('قطع كامري 2017'), findsOneWidget);
    expect(find.text('تشليح'), findsOneWidget);
    expect(find.text(AppStrings.openSavedAd), findsOneWidget);
    expect(find.text(AppStrings.instagram), findsOneWidget);
    expect(find.text(AppStrings.tiktok), findsOneWidget);
    expect(find.text(AppStrings.snap), findsOneWidget);
    expect(find.text(AppStrings.whatsapp), findsOneWidget);
    expect(find.text(AppStrings.haraj), findsWidgets);

    await tester.ensureVisible(find.text(AppStrings.whatsapp));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.whatsapp));
    await tester.pump();
    expect(find.text(AppStrings.copiedPaste), findsOneWidget);

    await tester.ensureVisible(find.text(AppStrings.openSavedAd));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.openSavedAd));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.adReady), findsOneWidget);
  });

  testWidgets('plans page shows four tiers, top-up, and a yearly toggle', (
    tester,
  ) async {
    final (services, _) = await testServices();
    await boot(tester, services);
    await tester.binding.setSurfaceSize(const Size(420, 4000));
    await tester.pumpWidget(LaqtaApp(services: services));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رصيدك: 15 نقطة'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.free), findsWidgets);
    expect(find.text(AppStrings.pro), findsOneWidget);
    expect(find.text(AppStrings.premium), findsOneWidget);
    expect(find.text(AppStrings.business), findsOneWidget);
    expect(find.text(AppStrings.currentPlan), findsOneWidget);
    expect(find.text(AppStrings.recommended), findsOneWidget);
    expect(find.text(AppStrings.forBusinesses), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('19'), findsOneWidget);
    expect(find.text('39'), findsOneWidget);
    expect(find.text('99'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text(AppStrings.billingMonthly), findsOneWidget);
    expect(find.text(AppStrings.billingYearly), findsOneWidget);
    expect(find.text(AppStrings.twoMonthsFree), findsOneWidget);
    for (final f in AppStrings.freeFeatures) {
      expect(find.text(f), findsOneWidget);
    }
    for (final f in AppStrings.proFeatures) {
      expect(find.text(f), findsOneWidget);
    }
    for (final f in AppStrings.premiumFeatures) {
      expect(find.text(f), findsOneWidget);
    }
    for (final f in AppStrings.businessFeatures) {
      expect(find.text(f), findsOneWidget);
    }
    expect(find.text(planEquivalence(PlanTier.free)), findsOneWidget);
    expect(find.text(planEquivalence(PlanTier.pro)), findsOneWidget);
    expect(find.text(planEquivalence(PlanTier.premium)), findsOneWidget);
    expect(find.text(planEquivalence(PlanTier.business)), findsOneWidget);
    expect(find.text(topUpEquivalence()), findsOneWidget);
    expect(find.text(AppStrings.topUpTitle), findsWidgets);
    expect(find.text(AppStrings.topUpOffer), findsOneWidget);
    expect(find.text(AppStrings.costPhotoAd), findsOneWidget);
    expect(find.text(AppStrings.subscribeNow), findsNWidgets(3));

    await tester.tap(find.text(AppStrings.billingYearly));
    await tester.pump();
    expect(find.text('190'), findsOneWidget);
    expect(find.text('390'), findsOneWidget);
    expect(find.text('990'), findsOneWidget);
    expect(find.text(AppStrings.perYear), findsNWidgets(3));
    expect(find.text('19'), findsNothing);
    expect(find.text('39'), findsNothing);
    expect(find.text('99'), findsNothing);
    // Top-up and free stay one-off / zero.
    expect(find.text('0'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);

    await tester.ensureVisible(find.text(AppStrings.topUpNow));
    await tester.tap(find.text(AppStrings.topUpNow));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.subscribeSoon), findsOneWidget);
  });
}
