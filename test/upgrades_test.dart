import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/features/settings/settings_page.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('My Ads tab lists saved ads and the empty state has a create CTA', (
    tester,
  ) async {
    final (services, _) = await testServices();
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(LaqtaApp(services: services));
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.navMarket));
    await tester.pumpAndSettle();
    expect(find.text('ما عندك إعلانات للحين'), findsOneWidget);
    expect(find.text('السوق يجي قريب'), findsNothing);

    await services.history.add(
      platform: 'haraj',
      tone: 'saudi',
      ad: const GeneratedAd(
        title: 'إعلان محفوظ',
        description: 'وصف الإعلان كامل',
        hashtags: ['حراج'],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('إعلان محفوظ'), findsOneWidget);
    expect(find.text('وصف الإعلان كامل'), findsOneWidget);
    expect(find.text(AppStrings.openSavedAd), findsOneWidget);
  });

  testWidgets('home quick tools are Arabic and Foreign speech, not Saudi voice', (
    tester,
  ) async {
    final (services, _) = await testServices();
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(LaqtaApp(services: services));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.toolVoice), findsOneWidget);
    expect(find.text(AppStrings.toolForeign), findsOneWidget);
    expect(find.textContaining('صوت سعودي'), findsNothing);
    expect(find.text(AppStrings.seeAllAds), findsNothing);
  });

  testWidgets('video editor offers AI at 10 pts and manual at 5 pts', (
    tester,
  ) async {
    final (services, _) = await testServices();
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(LaqtaApp(services: services));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('الإعدادات'), findsWidgets);

    Navigator.of(tester.element(find.byType(SettingsPage))).pushNamed(
      AppRoutes.editor,
    );
    await tester.pumpAndSettle();
    expect(find.text('تعديل بالذكاء الاصطناعي'), findsOneWidget);
    expect(find.text('تعديل بنفسك'), findsOneWidget);
    expect(find.text('١٠ نقاط'), findsOneWidget);
    expect(find.text('٥ نقاط'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('ai-edit')));
    await tester.tap(find.byKey(const ValueKey('ai-edit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const ValueKey('ai-edit')),
      findsNothing,
      reason: find.byType(Text).evaluate().map((e) => (e.widget as Text).data).join(' | '),
    );
    expect(find.text('فرصة اليوم…'), findsOneWidget);
    expect(find.text('لقطة · LAQTA'), findsOneWidget);
    expect(CreditCosts.videoAi, 10);
    expect(CreditCosts.videoManual, 5);
  });

  testWidgets('app language switch flips copy and direction', (tester) async {
    final (services, _) = await testServices();
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(LaqtaApp(services: services));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.text(AppStrings.navHome))),
      TextDirection.rtl,
    );

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التطبيق'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(services.settings.isEnglish, isTrue);
    expect(find.text('App language'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('App language'))),
      TextDirection.ltr,
    );
    expect(Copy(true).navAds, 'My Ads');
    expect(Copy(false).arabicSpeech, 'كلام بالعربي');
  });
}
