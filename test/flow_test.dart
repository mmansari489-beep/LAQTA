import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/features/snap_post/widgets/platform_preview.dart';
import 'package:laqta/main.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> boot(
  WidgetTester tester,
  AppServices services, {
  Size size = const Size(420, 900),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(LaqtaApp(services: services));
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> generate(WidgetTester tester) async {
  await tapVisible(tester, AppStrings.snapAndPost);
  await tapVisible(tester, AppStrings.fromGallery);
  await tapVisible(tester, AppStrings.generateAd);
}

void main() {
  group('onboarding', () {
    testWidgets('shows once on first launch, never again', (tester) async {
      final (services, _) = await testServices(onboarded: false);
      await boot(tester, services);
      expect(find.text(AppStrings.onboardTitles[0]), findsOneWidget);
      expect(find.text('1 من 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('onboard-dot-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('onboard-dot-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('onboard-dot-2')), findsOneWidget);
      expect(find.text(AppStrings.skip), findsOneWidget);

      await tester.tap(find.text(AppStrings.next));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.onboardTitles[1]), findsOneWidget);
      await tester.tap(find.text(AppStrings.next));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.onboardTitles[2]), findsOneWidget);
      expect(find.text(AppStrings.letsStart), findsOneWidget);
      await tester.tap(find.text(AppStrings.letsStart));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.loginTitle), findsNothing);
      expect(find.text('1 من 3'), findsNothing);

      // Then the (skippable) shop profile prompt.
      expect(find.text(AppStrings.profileSetupTitle), findsWidgets);
      expect(services.settings.onboardingDone, isTrue);
      await tester.tap(find.text(AppStrings.skip));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.snapAndPost), findsOneWidget);
      expect(services.settings.profilePromptDone, isTrue);
      expect(services.profile.hasProfile, isFalse);

      // Second launch (same storage): straight to Home.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(LaqtaApp(services: services));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.onboardTitles[0]), findsNothing);
      expect(find.text(AppStrings.snapAndPost), findsOneWidget);
    });

    testWidgets('skip on the first slide leaves the intro', (tester) async {
      final (services, _) = await testServices(onboarded: false);
      await boot(tester, services);
      await tester.tap(find.text(AppStrings.skip));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.onboardTitles[0]), findsNothing);
      expect(services.settings.onboardingDone, isTrue);
    });

    testWidgets('profile prompt is skipped once it was already answered', (
      tester,
    ) async {
      final (services, _) = await testServices(
        onboarded: false,
        initialPrefs: {'profile_prompt_done': true},
      );
      await boot(tester, services);
      await tester.tap(find.text(AppStrings.skip));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.loginTitle), findsNothing);
      expect(find.text(AppStrings.snapAndPost), findsOneWidget);
    });
  });

  group('shop profile', () {
    testWidgets('fill from the prompt → stored → sent with generate', (
      tester,
    ) async {
      final (services, reqs) = await testServices(onboarded: false);
      await boot(tester, services);
      await tester.tap(find.text(AppStrings.skip)); // intro
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.loginTitle), findsNothing);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'بقالة النخيل');
      await tester.enterText(fields.at(1), 'جدة');
      await tester.enterText(fields.at(2), '0500000000');
      await tester.pump();
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();

      expect(services.profile.profile.name, 'بقالة النخيل');
      expect(services.profile.shopJson, {
        'name': 'بقالة النخيل',
        'city': 'جدة',
        'phone': '0500000000',
      });
      // Home greets by shop name and no longer nags.
      expect(find.textContaining('بقالة النخيل'), findsWidgets);
      expect(find.text(AppStrings.profileSetupTitle), findsNothing);

      await generate(tester);
      final freeBody = jsonDecode(reqs.single.body) as Map<String, dynamic>;
      expect(freeBody.containsKey('shop'), isFalse);
      await services.credits.setPlan(PlanTier.pro);
      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      await tapVisible(tester, AppStrings.fromGallery);
      await tapVisible(tester, AppStrings.generateAd);
      final body = jsonDecode(reqs.last.body) as Map<String, dynamic>;
      expect(body['shop'], {
        'name': 'بقالة النخيل',
        'city': 'جدة',
        'phone': '0500000000',
      });
    });

    testWidgets('editable from حسابي and persists', (tester) async {
      final (services, _) = await testServices();
      await services.profile.save(const ShopProfile(name: 'محل قديم'));
      await boot(tester, services);
      await tester.tap(find.text(AppStrings.navAccount));
      await tester.pumpAndSettle();
      expect(find.text('محل قديم'), findsWidgets);
      await tapVisible(tester, AppStrings.editShop);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'محل جديد');
      await tester.pump();
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();
      expect(services.profile.profile.name, 'محل جديد');
    });

    testWidgets('empty profile: friendly nudge on Home and in حسابي', (
      tester,
    ) async {
      final (services, _) = await testServices();
      await boot(tester, services);
      expect(find.text(AppStrings.profileSetupTitle), findsNothing);
      await tester.tap(find.text(AppStrings.navAccount));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.profileEmptyTitle), findsOneWidget);
      expect(find.text(AppStrings.addShop), findsOneWidget);
    });
  });

  group('ready post', () {
    testWidgets('plan goes to the request and shows as an AI chip', (
      tester,
    ) async {
      final (services, reqs) = await testServices();
      await services.credits.setPlan(PlanTier.pro);
      await boot(tester, services);
      await generate(tester);
      final body = jsonDecode(reqs.single.body) as Map<String, dynamic>;
      expect(body['plan'], 'pro');
      expect(find.text(aiLevelLabel(PlanTier.pro)), findsOneWidget);
      expect(find.text(aiLevelLabel(PlanTier.free)), findsNothing);
    });

    testWidgets('preview toggle switches Snap / Instagram / TikTok', (
      tester,
    ) async {
      final (services, _) = await testServices();
      await boot(tester, services);
      await generate(tester);
      PreviewKind current() =>
          tester.widget<PlatformPreview>(find.byType(PlatformPreview)).kind;
      // Default platform is haraj → generic post.
      expect(current(), PreviewKind.instagram);
      await tapVisible(tester, PreviewKind.snap.label);
      await tester.pumpAndSettle();
      expect(current(), PreviewKind.snap);
      await tapVisible(tester, PreviewKind.tiktok.label);
      await tester.pumpAndSettle();
      expect(current(), PreviewKind.tiktok);
    });

    testWidgets('editing the text changes what is copied and previewed', (
      tester,
    ) async {
      final (services, _) = await testServices();
      await boot(tester, services);
      await generate(tester);

      final field = find.descendant(
        of: find.byKey(const ValueKey('post-text')),
        matching: find.byType(EditableText),
      );
      await tester.scrollUntilVisible(
        field,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, 'عنوان جديد\nوصف جديد\n#وسم');
      await tester.pump();
      expect(
        tester.widget<PlatformPreview>(find.byType(PlatformPreview)).text,
        contains('عنوان جديد'),
      );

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
      expect(copied, 'عنوان جديد\nوصف جديد\n#وسم');
    });
  });

  group('small screen + big text (360dp, 1.8x)', () {
    testWidgets('no overflow across the main screens', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final (services, _) = await testServices(onboarded: false);
      await boot(tester, services, size: const Size(360, 640));
      expect(tester.takeException(), isNull, reason: 'onboarding 1');
      await tester.tap(find.text(AppStrings.next));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'onboarding 2');
      await tester.tap(find.text(AppStrings.next));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'onboarding 3');
      await tester.tap(find.text(AppStrings.letsStart));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.loginTitle), findsNothing);
      expect(tester.takeException(), isNull, reason: 'profile setup');
      await tester.tap(find.text(AppStrings.skip));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'home');

      await generate(tester);
      expect(tester.takeException(), isNull, reason: 'ready post');
      expect(find.text(AppStrings.adReady), findsOneWidget);
      await tapVisible(tester, PreviewKind.snap.label);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'snap preview');
      await tapVisible(tester, PreviewKind.tiktok.label);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'tiktok preview');
    });

    testWidgets('account, plans and profile fit too', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final (services, _) = await testServices();
      await services.profile.save(
        const ShopProfile(
          name: 'بقالة النخيل للمواد الغذائية والمنزلية',
          city: 'المدينة المنورة',
          phone: '0500000000',
          activity: 'مطعم / كافيه',
        ),
      );
      await boot(tester, services, size: const Size(360, 640));
      expect(tester.takeException(), isNull, reason: 'home with shop');
      await tester.tap(find.text(AppStrings.navAccount));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'account');
      await tapVisible(tester, AppStrings.editShop);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'profile edit');
      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      await tapVisible(tester, AppStrings.seePlans);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'plans');
      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      for (final tab in [AppStrings.navMarket, AppStrings.navTools]) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
    });
  });
}
