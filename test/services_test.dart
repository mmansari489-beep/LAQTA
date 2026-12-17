import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/services/ad_service.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/features/snap_post/widgets/platform_preview.dart';
import 'package:laqta/services/history_service.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/services/credit_service.dart';
import 'package:laqta/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  group('CreditService', () {
    test('free plan starts at 15 and deducts a photo ad', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var now = DateTime(2026, 12, 6, 10);
      final c = CreditService(prefs, clock: () => now);
      expect(c.plan, PlanTier.free);
      expect(c.balance, 15);
      expect(c.canAfford(CreditCosts.photoAd), isTrue);
      await c.consume(CreditCosts.photoAd);
      expect(c.balance, 10);
      await c.consume(CreditCosts.photoAd);
      await c.consume(CreditCosts.photoAd);
      expect(c.balance, 0);
      expect(c.canAfford(CreditCosts.photoAd), isFalse);
      now = DateTime(2026, 12, 7, 0, 5);
      expect(c.balance, 15, reason: 'free plan resets the next local day');
    });

    test(
      'quick edit costs 2 and is refused when the balance is too low',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final c = CreditService(prefs, clock: () => DateTime(2026, 12, 6));
        await c.consume(13); // leave 2
        expect(c.canAfford(CreditCosts.quickEdit), isTrue);
        expect(await c.consume(CreditCosts.quickEdit), isTrue);
        expect(c.balance, 0);
        expect(c.canAfford(CreditCosts.quickEdit), isFalse);
        expect(await c.consume(CreditCosts.quickEdit), isFalse);
        expect(c.balance, 0);
      },
    );

    test('persists across instances', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime(2026, 12, 6);
      await CreditService(prefs, clock: () => now).consume(CreditCosts.photoAd);
      expect(CreditService(prefs, clock: () => now).balance, 10);
    });

    test('pro has 300 credits and resets monthly, not daily', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var now = DateTime(2026, 12, 6);
      final c = CreditService(prefs, clock: () => now, plan: PlanTier.pro);
      expect(c.balance, 300);
      await c.consume(50);
      expect(c.balance, 250);
      now = DateTime(2026, 12, 20);
      expect(c.balance, 250, reason: 'same calendar month');
      now = DateTime(2027, 1, 1);
      expect(c.balance, 300, reason: 'new month grants a fresh allotment');
    });

    test('premium has 1000 credits per month', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = CreditService(
        prefs,
        clock: () => DateTime(2026, 12, 6),
        plan: PlanTier.premium,
      );
      expect(c.balance, 1000);
      expect(c.canAfford(CreditCosts.photoAd), isTrue);
    });

    test('setPlan persists and grants the new allotment', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime(2026, 12, 6);
      final c = CreditService(prefs, clock: () => now);
      await c.consume(CreditCosts.photoAd);
      await c.setPlan(PlanTier.pro);
      expect(CreditService(prefs, clock: () => now).plan, PlanTier.pro);
      expect(CreditService(prefs, clock: () => now).balance, 300);
    });

    test('addCredits top-up stacks on the current period', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = CreditService(prefs, clock: () => DateTime(2026, 12, 6));
      await c.addCredits(CreditTopUp.credits);
      expect(c.balance, 15 + 100);
    });

    test('published costs and photo-ad equivalence match Ahmed\'s table', () {
      expect(CreditCosts.photoAd, 5);
      expect(CreditCosts.quickEdit, 2);
      expect(CreditCosts.backgroundRemoval, 5);
      expect(CreditCosts.videoCaptionsPerMinute, 15);
      expect(CreditCosts.saudiVoicePerMinute, 10);
      expect(PlanTier.free.creditsPerPeriod, 15);
      expect(PlanTier.free.photoAdsPerPeriod, 3);
      expect(PlanTier.pro.creditsPerPeriod, 300);
      expect(PlanTier.pro.photoAdsPerPeriod, 60);
      expect(PlanTier.premium.creditsPerPeriod, 1000);
      expect(PlanTier.premium.photoAdsPerPeriod, 200);
      expect(PlanTier.business.creditsPerPeriod, 3500);
      expect(PlanTier.business.monthlyPriceSar, 99);
      expect(PlanTier.business.photoAdsPerPeriod, 700);
      expect(PlanTier.pro.yearlyPriceSar, 190);
      expect(PlanTier.premium.yearlyPriceSar, 390);
      expect(PlanTier.business.yearlyPriceSar, 990);
      expect(PlanTier.free.yearlyPriceSar, 0);
      expect(CreditTopUp.credits, 100);
      expect(CreditTopUp.priceSar, 9);
      expect(CreditTopUp.photoAds, 20);
      expect(planEquivalence(PlanTier.free), 'تقريباً 3 إعلانات صورة في اليوم');
      expect(planEquivalence(PlanTier.pro), 'تقريباً 60 إعلان صورة بالشهر');
      expect(
        planEquivalence(PlanTier.premium),
        'تقريباً 200 إعلان صورة بالشهر',
      );
      expect(
        planEquivalence(PlanTier.business),
        'تقريباً 700 إعلان صورة بالشهر',
      );
      expect(topUpEquivalence(), 'تقريباً 20 إعلان صورة');
    });
  });

  group('HistoryService', () {
    test('adds newest first, updates, caps and persists', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final h = HistoryService(
        prefs,
        maxItems: 2,
        thumbnailer: (_) async => null,
      );
      const ad = GeneratedAd(title: 'a', description: 'd', hashtags: ['x']);
      final first = await h.add(platform: 'haraj', tone: 'saudi', ad: ad);
      await h.add(
        platform: 'snap',
        tone: 'funny',
        ad: const GeneratedAd(title: 'b', description: 'd', hashtags: []),
      );
      await h.add(
        platform: 'tiktok',
        tone: 'formal',
        ad: const GeneratedAd(title: 'c', description: 'd', hashtags: []),
      );
      expect(h.items.map((e) => e.ad.title), ['c', 'b']);
      await h.updateAd(
        h.items.first.id,
        const GeneratedAd(title: 'c2', description: 'd', hashtags: []),
      );
      expect(HistoryService(prefs).items.first.ad.title, 'c2');
      expect(first.id, isNotEmpty);
    });

    test('old history without a card image still loads the thumbnail', () async {
      final thumb = base64Encode(tinyPng);
      SharedPreferences.setMockInitialValues({
        'history_v1': jsonEncode([
          {
            'id': 'old-1',
            'created_at': 1,
            'platform': 'haraj',
            'tone': 'saudi',
            'ad': {
              'title': 'قديم',
              'description': 'وصف كامل محفوظ',
              'hashtags': <String>[],
            },
            'thumb': thumb,
          },
        ]),
      });
      final prefs = await SharedPreferences.getInstance();
      final entry = HistoryService(prefs).items.single;
      expect(entry.ad.description, 'وصف كامل محفوظ');
      expect(entry.imageBase64, isNull);
      expect(entry.previewBytes, tinyPng);
    });

    test('uses a stored larger image when one was saved', () async {
      final thumb = base64Encode(tinyPng);
      final larger = base64Encode(Uint8List.fromList([0xFF, 0xD8, 0xFF, 9]));
      SharedPreferences.setMockInitialValues({
        'history_v1': jsonEncode([
          {
            'id': 'new-1',
            'created_at': 2,
            'platform': 'snap',
            'tone': 'saudi',
            'ad': {
              'title': 'جديد',
              'description': 'وصف',
              'hashtags': <String>[],
            },
            'thumb': thumb,
            'image': larger,
          },
        ]),
      });
      final prefs = await SharedPreferences.getInstance();
      final entry = HistoryService(prefs).items.single;
      expect(entry.previewBytes, Uint8List.fromList([0xFF, 0xD8, 0xFF, 9]));
      expect(entry.thumbBytes, tinyPng);
    });

    test('small new photos are kept beside the thumbnail', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final h = HistoryService(
        prefs,
        thumbnailer: (_) async => 'thumb',
        cardEncoder: (_) async => 'should-not-run',
      );
      final added = await h.add(
        platform: 'haraj',
        tone: 'saudi',
        ad: const GeneratedAd(title: 't', description: 'd', hashtags: []),
        imageBytes: Uint8List.fromList(tinyPng),
      );
      expect(added.thumbBase64, 'thumb');
      expect(added.imageBase64, base64Encode(tinyPng));
      expect(added.previewBytes, tinyPng);
      final reloaded = HistoryService(prefs).items.single;
      expect(reloaded.imageBase64, added.imageBase64);
      expect(reloaded.ad.title, 't');
    });

    test('corrupted storage does not crash', () async {
      SharedPreferences.setMockInitialValues({'history_v1': '{not json'});
      final prefs = await SharedPreferences.getInstance();
      expect(HistoryService(prefs).items, isEmpty);
    });
  });

  group('AdService', () {
    test(
      'generate sends image + platform + tone and parses the result',
      () async {
        final (s, reqs) = await testServices();
        final ad = await s.ads.generate(
          image: tinyPng,
          mimeType: 'image/png',
          platform: 'tiktok',
          tone: 'funny',
          plan: PlanTier.free,
        );
        final body = jsonDecode(reqs.single.body) as Map<String, dynamic>;
        expect(reqs.single.url.toString(), 'http://test/v1/ads/generate');
        expect(body['platform'], 'tiktok');
        expect(body['tone'], 'funny');
        expect(body['mimeType'], 'image/png');
        expect(base64Decode(body['imageBase64'] as String), tinyPng);
        expect(ad.title, 'يد سوني أصلية');
        expect(ad.suggestedPrice, 180);
        expect(ad.hashtags, ['حراج', 'سوني']);
      },
    );

    test(
      'edit re-calls with previous result + instruction (no image)',
      () async {
        final (s, reqs) = await testServices();
        const prev = GeneratedAd(
          title: 't',
          description: 'd',
          hashtags: ['h'],
          suggestedPrice: 150,
        );
        await s.ads.edit(
          previous: prev,
          instruction: EditInstruction.english,
          platform: 'haraj',
          tone: 'saudi',
          plan: PlanTier.free,
        );
        final body = jsonDecode(reqs.single.body) as Map<String, dynamic>;
        expect(body['instruction'], 'english');
        expect((body['previous'] as Map)['title'], 't');
        expect(body.containsKey('imageBase64'), isFalse);
      },
    );

    test('edit keeps the previous price if the rewrite drops it', () async {
      final (s, _) = await testServices(
        handler: (_) => http.Response.bytes(
          utf8.encode(jsonEncode(adJson(price: null))),
          200,
        ),
      );
      const prev = GeneratedAd(
        title: 't',
        description: 'd',
        hashtags: [],
        suggestedPrice: 150,
      );
      final ad = await s.ads.edit(
        previous: prev,
        instruction: EditInstruction.shorter,
        platform: 'haraj',
        tone: 'saudi',
        plan: PlanTier.free,
      );
      expect(ad.suggestedPrice, 150);
    });

    test('errors are phrased in Saudi Arabic', () async {
      for (final (code, msg) in [
        (429, AppStrings.errBusy),
        (413, AppStrings.errTooBig),
        (500, AppStrings.errServer),
        (504, AppStrings.errTimeout),
      ]) {
        final (s, _) = await testServices(
          handler: (_) => http.Response('{}', code),
        );
        await expectLater(
          s.ads.generate(
            image: tinyPng,
            mimeType: 'image/png',
            platform: 'haraj',
            tone: 'saudi',
            plan: PlanTier.free,
          ),
          throwsA(isA<ApiException>().having((e) => e.message, 'message', msg)),
        );
      }
    });

    test('network failure → friendly message', () async {
      final (s, _) = await testServices(
        handler: (_) => throw const SocketException('down'),
      );
      await expectLater(
        s.ads.generate(
          image: tinyPng,
          mimeType: 'image/png',
          platform: 'haraj',
          tone: 'saudi',
          plan: PlanTier.free,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            AppStrings.errNetwork,
          ),
        ),
      );
    });

    test('an empty AI answer is rejected', () async {
      final (s, _) = await testServices(
        handler: (_) => http.Response('{"title":"","description":""}', 200),
      );
      await expectLater(
        s.ads.generate(
          image: tinyPng,
          mimeType: 'image/png',
          platform: 'haraj',
          tone: 'saudi',
          plan: PlanTier.free,
        ),
        throwsA(isA<ApiException>()),
      );
    });

    test('generate sends the plan id for every tier', () async {
      for (final tier in PlanTier.values) {
        final (s, reqs) = await testServices();
        await s.ads.generate(
          image: tinyPng,
          mimeType: 'image/png',
          platform: 'haraj',
          tone: 'saudi',
          plan: tier,
        );
        final body = jsonDecode(reqs.single.body) as Map<String, dynamic>;
        expect(body['plan'], tier.id);
      }
      expect(PlanTier.values.map((t) => t.id), [
        'free',
        'pro',
        'premium',
        'business',
      ]);
    });

    test('edit sends the plan id too', () async {
      final (s, reqs) = await testServices();
      await s.ads.edit(
        previous: const GeneratedAd(title: 't', description: 'd', hashtags: []),
        instruction: EditInstruction.stronger,
        platform: 'haraj',
        tone: 'saudi',
        plan: PlanTier.premium,
      );
      final body = jsonDecode(reqs.single.body) as Map<String, dynamic>;
      expect(body['plan'], 'premium');
    });

    test('generate sends the shop object only when it has content', () async {
      final (s, reqs) = await testServices();
      await s.ads.generate(
        image: tinyPng,
        mimeType: 'image/png',
        platform: 'haraj',
        tone: 'saudi',
        plan: PlanTier.pro,
        shop: const {'name': 'بقالة الورد', 'city': 'جدة'},
      );
      await s.ads.generate(
        image: tinyPng,
        mimeType: 'image/png',
        platform: 'haraj',
        tone: 'saudi',
        plan: PlanTier.pro,
        shop: const {},
      );
      await s.ads.generate(
        image: tinyPng,
        mimeType: 'image/png',
        platform: 'haraj',
        tone: 'saudi',
        plan: PlanTier.pro,
      );
      final bodies = [
        for (final r in reqs) jsonDecode(r.body) as Map<String, dynamic>,
      ];
      expect(bodies[0]['shop'], {'name': 'بقالة الورد', 'city': 'جدة'});
      expect(bodies[1].containsKey('shop'), isFalse);
      expect(bodies[2].containsKey('shop'), isFalse);
    });
  });

  group('ProfileService', () {
    test('starts empty and saves / reloads from storage', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final svc = ProfileService(prefs);
      expect(svc.hasProfile, isFalse);
      expect(svc.shopJson, isNull);
      await svc.save(
        const ShopProfile(
          name: ' بقالة الورد ',
          city: 'جدة',
          phone: '0500000000',
          activity: 'بقالة',
        ),
      );
      expect(svc.hasProfile, isTrue);
      final again = ProfileService(prefs);
      expect(again.profile.name, 'بقالة الورد');
      expect(again.profile.city, 'جدة');
      expect(again.profile.phone, '0500000000');
      expect(again.profile.activity, 'بقالة');
    });

    test('shopJson skips empty fields and never includes the logo', () async {
      SharedPreferences.setMockInitialValues({});
      final svc = ProfileService(await SharedPreferences.getInstance());
      await svc.save(
        const ShopProfile(name: 'محلي', phone: '055', logoBase64: 'AAAA'),
      );
      expect(svc.shopJson, {'name': 'محلي', 'phone': '055'});
    });

    test('the logo survives a reload; clear wipes everything', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final svc = ProfileService(prefs);
      await svc.save(ShopProfile(name: 'م', logoBase64: base64Encode(tinyPng)));
      expect(ProfileService(prefs).profile.logoBytes, tinyPng);
      await svc.clear();
      expect(svc.hasProfile, isFalse);
      expect(ProfileService(prefs).hasProfile, isFalse);
    });

    test('corrupted storage gives an empty profile', () async {
      SharedPreferences.setMockInitialValues({'shop_profile': '{nope'});
      final svc = ProfileService(await SharedPreferences.getInstance());
      expect(svc.hasProfile, isFalse);
    });

    test('notifies listeners on save', () async {
      SharedPreferences.setMockInitialValues({});
      final svc = ProfileService(await SharedPreferences.getInstance());
      var n = 0;
      svc.addListener(() => n++);
      await svc.save(const ShopProfile(name: 'x'));
      expect(n, 1);
    });
  });

  group('Onboarding flags', () {
    test('default false, persist once set', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final s = SettingsService(prefs);
      expect(s.onboardingDone, isFalse);
      expect(s.profilePromptDone, isFalse);
      await s.setOnboardingDone();
      await s.setProfilePromptDone();
      final again = SettingsService(prefs);
      expect(again.onboardingDone, isTrue);
      expect(again.profilePromptDone, isTrue);
    });
  });

  group('PostParts', () {
    test('splits headline, body and hashtag lines', () {
      final p = PostParts.parse('عنوان\nسطر وصف\n#حراج #سوني');
      expect(p.headline, 'عنوان');
      expect(p.body, 'سطر وصف');
      expect(p.hashtags, ['#حراج', '#سوني']);
    });
  });

  test(
    'SettingsService: runtime override beats the default and can be reset',
    () async {
      SharedPreferences.setMockInitialValues({});
      final s = SettingsService(await SharedPreferences.getInstance());
      expect(s.baseUrl, 'http://10.0.2.2:8787');
      await s.setBaseUrl(' https://laqta.example.com/ ');
      expect(s.baseUrl, 'https://laqta.example.com');
      await s.setBaseUrl(null);
      expect(s.baseUrl, 'http://10.0.2.2:8787');
    },
  );

  test('Arabic labels', () {
    expect(creditBalanceText(15), 'رصيدك: 15 نقطة');
    expect(creditBalanceText(10), 'رصيدك: 10 نقاط');
    expect(creditBalanceText(2), 'رصيدك: نقطتين');
    expect(creditBalanceText(1), 'رصيدك: نقطة واحدة');
    expect(creditBalanceText(0), 'خلصت نقاطك');
    final now = DateTime(2026, 12, 6, 12);
    expect(
      timeAgoAr(now.subtract(const Duration(hours: 2)), now: now),
      'قبل ساعتين',
    );
    expect(timeAgoAr(now.subtract(const Duration(days: 1)), now: now), 'أمس');
  });
}
