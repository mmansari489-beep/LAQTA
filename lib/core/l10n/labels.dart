import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/features/plans/plan_tier.dart';

/// Platform / tone ids are what the proxy expects.
const platformIds = ['snap', 'tiktok', 'haraj', 'instagram', 'whatsapp'];
const toneIds = ['saudi', 'formal', 'funny'];

String platformLabel(String id) => switch (id) {
  'snap' => AppStrings.snap,
  'tiktok' => AppStrings.tiktok,
  'haraj' => AppStrings.haraj,
  'instagram' => AppStrings.instagram,
  'whatsapp' => AppStrings.whatsapp,
  'laqta' => AppStrings.appName,
  _ => id,
};

String toneLabel(String id) => switch (id) {
  'saudi' => AppStrings.toneSaudi,
  'formal' => AppStrings.toneFormal,
  'funny' => AppStrings.toneFunny,
  _ => id,
};

/// Arabic number agreement for "point": 1, 2, 3–10, then 11+ singular.
String creditWord(int n) {
  final a = n.abs();
  if (a == 1) return 'نقطة';
  if (a == 2) return 'نقطتين';
  if (a >= 3 && a <= 10) return 'نقاط';
  return 'نقطة';
}

/// Visible usage meter. Point counts stay internal.
String usageMeterLabel({
  required int percent,
  required bool unlimited,
  required bool english,
}) {
  if (unlimited) return english ? 'Open' : '100% مفتوح';
  if (percent <= 0) return english ? '0% left' : 'المتبقي 0%';
  return english ? '$percent% left' : 'المتبقي $percent%';
}

/// Home / snap balance copy with Arabic number agreement.
String creditBalanceText(int balance) {
  if (balance <= 0) return 'خلصت نقاطك';
  if (balance == 1) return 'رصيدك: نقطة واحدة';
  if (balance == 2) return 'رصيدك: نقطتين';
  return 'رصيدك: $balance ${creditWord(balance)}';
}

String creditBalanceShort(int balance) {
  if (balance <= 0) return 'خلصت نقاطك';
  if (balance == 1) return 'نقطة واحدة';
  if (balance == 2) return 'نقطتين';
  return '$balance ${creditWord(balance)}';
}

/// e.g. «3 إعلانات صورة» / «60 إعلان صورة».
String photoAdsPhrase(int n) {
  if (n == 1) return 'إعلان صورة واحد';
  if (n == 2) return 'إعلانا صورة';
  if (n >= 3 && n <= 10) return '$n إعلانات صورة';
  return '$n إعلان صورة';
}

/// Helpful line under a plan card, e.g. «تقريباً 60 إعلان صورة بالشهر».
String planEquivalence(PlanTier plan) {
  final phrase = photoAdsPhrase(plan.photoAdsPerPeriod);
  return plan.reset == CreditReset.daily
      ? 'تقريباً $phrase في اليوم'
      : 'تقريباً $phrase بالشهر';
}

/// Helpful line under the top-up card, e.g. «تقريباً 20 إعلان صورة».
String topUpEquivalence() => 'تقريباً ${photoAdsPhrase(CreditTopUp.photoAds)}';

String timeAgoAr(DateTime when, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(when);
  if (diff.inMinutes < 1) return 'الحين';
  if (diff.inMinutes < 60) {
    final m = diff.inMinutes;
    return m == 1 ? 'قبل دقيقة' : (m == 2 ? 'قبل دقيقتين' : 'قبل $m دقايق');
  }
  if (diff.inHours < 24) {
    final h = diff.inHours;
    return h == 1 ? 'قبل ساعة' : (h == 2 ? 'قبل ساعتين' : 'قبل $h ساعات');
  }
  if (diff.inDays == 1) return 'أمس';
  if (diff.inDays < 30) return 'قبل ${diff.inDays} أيام';
  return '${when.year}/${when.month}/${when.day}';
}

/// The Gemini tier each plan gets, as a short label («ذكاء برو»).
String aiLevelLabel(PlanTier plan) => switch (plan) {
  PlanTier.free => 'ذكاء سريع',
  PlanTier.pro => 'ذكاء برو',
  PlanTier.premium => 'ذكاء بريميوم',
  PlanTier.business => 'ذكاء أعمال',
};

String planName(PlanTier plan) => switch (plan) {
  PlanTier.free => AppStrings.free,
  PlanTier.pro => AppStrings.pro,
  PlanTier.premium => AppStrings.premium,
  PlanTier.business => AppStrings.business,
};
