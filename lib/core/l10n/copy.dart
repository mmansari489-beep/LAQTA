import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/settings_service.dart';
import 'package:material_ui/material_ui.dart';

/// Rebuilds every [Copy.of] caller when language, theme, or defaults change.
class SettingsScope extends InheritedNotifier<SettingsService> {
  const SettingsScope({
    super.key,
    required SettingsService settings,
    required super.child,
  }) : super(notifier: settings);
}

/// Live Arabic / English copy. Arabic strings match [AppStrings] where the
/// tests look them up, so the default locale stays the current app.
class Copy {
  const Copy(this.english);

  final bool english;

  static Copy of(BuildContext context) {
    context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    return Copy(AppScope.of(context).settings.isEnglish);
  }

  String pick(String ar, String en) => english ? en : ar;

  String get navHome => AppStrings.navHome;
  String get navAds => pick(AppStrings.navMarket, 'My Ads');
  String get navTools => pick(AppStrings.navTools, 'Tools');
  String get navAccount => pick(AppStrings.navAccount, 'Account');

  String get snapAndPost => pick(AppStrings.snapAndPost, 'Snap & post');
  String get snapAndPostHint =>
      pick(AppStrings.snapAndPostHint, 'A photo or video, and we write the ad');
  String get snapOutcome =>
      pick('ارفع صورة ← إعلان جاهز للنشر', 'Upload a photo → a ready ad');
  String get tryExample => pick('جرّب بمثال', 'Try with example');
  String get toolVideoOutcome =>
      pick('فيديو قصير ← مونتاج سريع للبيع', 'Short video → a quick sales edit');
  String get toolArabicOutcome =>
      pick('نص الإعلان يطلع بالعربي', 'The ad text comes out in Arabic');
  String get toolForeignOutcome =>
      pick('نص الإعلان يطلع بالأجنبي', 'The ad text comes out in English');
  String get exampleBanner =>
      pick('هذا مثال، وما ينقص من استخدامك', 'This is an example and does not use your meter');
  String get studioTitle => pick('خلفيات استوديو', 'Studio backgrounds');
  String get studioLock =>
      pick('خلفيات الاستوديو تفتح مع برو', 'Studio backgrounds unlock with Pro');
  String get nicheTitle => pick('قوالب حسب المجال', 'Templates by niche');
  String get nicheLock =>
      pick('قوالب المجال تفتح مع بريميوم', 'Niche templates unlock with Premium');
  String get aiVideoLock =>
      pick('تعديل الفيديو بالذكاء يفتح مع برو', 'AI video editing unlocks with Pro');
  String get storeApplyNote => pick(
    'بيانات المتجر تنحفظ، وتنضاف للإعلان تلقائيًا مع برو وبريميوم',
    'Store details are saved, and they are added to the ad automatically on Pro and Premium',
  );
  String get usageHistory => pick('سجل الاستخدام', 'Usage history');
  String get usageEmpty => pick('ما استخدمت LAQTA للحين', 'No LAQTA use yet');
  String get quickTools => pick(AppStrings.quickTools, 'Quick tools');
  String get recentPosts => pick(AppStrings.recentPosts, 'Your latest posts');
  String get seeAll => pick(AppStrings.seeAllAds, 'See all');
  String get toolVideo => pick('فيديو\nبكتابة', 'Video\ncaptions');
  String get toolArabic => pick(AppStrings.toolVoice, 'Arabic\ntext');
  String get toolForeign => pick(AppStrings.toolForeign, 'Foreign\ntext');
  String get greet => pick(AppStrings.greet, 'Hello');
  String get greetSubtitle =>
      pick(AppStrings.greetSubtitle, 'Your ad is ready in seconds');
  String get languageSetArabic =>
      pick('لغة نص الإعلان: عربي', 'Ad text language: Arabic');
  String get languageSetForeign =>
      pick('لغة نص الإعلان: أجنبي', 'Ad text language: Foreign');

  String get myAdsTitle => pick('إعلاناتي', 'My Ads');
  String get myAdsEmptyTitle =>
      pick('ما عندك إعلانات للحين', 'No ads yet');
  String get myAdsEmptyBody =>
      pick('صوّر منتجك وبنكتب لك الإعلان.', 'Snap a product and we will write the ad.');
  String get myAdsAction => pick(AppStrings.snapAndPost, 'Snap & post');

  String get toolsTitle => pick(AppStrings.toolsTitle, 'Tools');
  String get toolsVideoGroup => pick('الفيديو', 'Video');
  String get toolsSpeechGroup => pick('لغة النص', 'Text language');
  String get toolsSoonGroup => pick('قريبًا', 'Coming soon');
  String get toolVideoTitle => pick('فيديو بكتابة', 'Video with captions');
  String get toolVideoSub =>
      pick('تعديل بالذكاء أو بنفسك', 'AI edit or edit it yourself');
  String get toolArabicTitle => pick('نص بالعربي', 'Arabic text');
  String get toolForeignTitle => pick('نص بالأجنبي', 'Foreign text');
  String get toolSpeechSub =>
      pick('لغة نص الإعلان فقط، بدون تعليق صوتي', 'Ad text language only, no voiceover');
  String get toolSoonTitle => pick('إزالة الخلفية والقوالب', 'Background and templates');
  String get toolSoonSub => pick(AppStrings.comingSoon, 'Coming soon');

  String get settingsTitle => pick('الإعدادات', 'Settings');
  String get settingsAccount => pick('الحساب', 'Account');
  String get settingsAccountSub =>
      pick('الاستخدام وحذف الحساب', 'Usage and delete account');
  String get settingsStore => pick('المحل', 'Store');
  String get settingsStoreSub =>
      pick('الاسم ورقم التواصل', 'Name and contact number');
  String get settingsAds => pick('الإعلانات', 'Ads');
  String get settingsAdsSub =>
      pick('اللغة والنبرة الافتراضية', 'Default language and tone');
  String get settingsApp => pick('التطبيق', 'App');
  String get settingsAppSub =>
      pick('اللغة والمظهر والتنبيهات', 'Language, theme, and alerts');
  String get settingsHelp => pick('الدعم والقانونية', 'Help & legal');
  String get settingsHelpSub =>
      pick('تواصل، الخصوصية، والشروط', 'Contact, privacy, and terms');

  String get appLanguage => pick('لغة التطبيق', 'App language');
  String get arabicLanguage => pick('العربية', 'Arabic');
  String get englishLanguage => pick('English', 'English');
  String get themeLabel => pick('المظهر', 'Theme');
  String get themeLight => pick('فاتح', 'Light');
  String get themeDark => pick('داكن', 'Dark');
  String get notifications => pick('التنبيهات', 'Notifications');
  String get adLanguage => pick('لغة الإعلان', 'Ad language');
  String get arabicSpeech => pick('نص بالعربي', 'Arabic text');
  String get foreignSpeech => pick('نص بالأجنبي', 'Foreign text');
  String get toneLabel => pick(AppStrings.tone, 'Tone');
  String get storeName => pick(AppStrings.shopName, 'Store name');
  String get storePhone => pick(AppStrings.shopPhone, 'Contact number');
  String get save => pick(AppStrings.save, 'Save');
  String get saved => pick('تم الحفظ', 'Saved');
  String get pointsHistory => pick('سجل النقاط', 'Points history');
  String get pointsEmpty =>
      pick('ما فيه خصومات للحين', 'No deductions yet');
  String get usePhoto => pick('إعلان من صورة', 'Photo ad');
  String get useVideoAi => pick('تعديل فيديو بالذكاء', 'AI video edit');
  String get useVideoManual => pick('تعديل فيديو يدوي', 'Manual video edit');
  String get pointsUnit => pick('نقاط', 'pts');
  String get supportTitle => pick('الدعم', 'Support');
  static const contactEmail = 'laqta1100@gmail.com';

  String get supportBody => pick(
    'راسلنا على $contactEmail ونرد عليك.',
    'Email $contactEmail and we will reply.',
  );
  String get privacyLinkSub => pick(
    'الصفحة العامة /privacy-policy',
    'Public page /privacy-policy',
  );
  String get termsLinkSub => pick(
    'الصفحة العامة /terms',
    'Public page /terms',
  );
  String get deleteLinkTitle => pick('حذف الحساب والبيانات', 'Delete account and data');
  String get deleteLinkSub => pick(
    'الصفحة العامة /delete-account',
    'Public page /delete-account',
  );
  String get privacyTitle => pick('سياسة الخصوصية', 'Privacy policy');
  String get privacyBody => pick(
    'الصور وبيانات المحل تروح لسيرفر LAQTA عشان نكتب الإعلان، والمفتاح ما ينحط في التطبيق. تقدر تحذف حسابك وبياناتك من إعدادات الحساب.',
    'Photos and store details go to the LAQTA server so we can write the ad. The AI key never lives in the app. You can delete your account and data from Account settings.',
  );
  String get termsTitle => pick('شروط الاستخدام', 'Terms of use');
  String get termsBody => pick(
    'LAQTA يكتب لك إعلان جاهز وتنسخه أو تشاركه. مقياس الاستخدام يوضح الباقي من باقتك. بعض الأدوات تنضاف تدريجيًا.',
    'LAQTA writes a ready ad that you copy or share. The usage meter shows what is left on your plan. Some tools arrive in later updates.',
  );
  String get openSettings => pick('الإعدادات', 'Settings');

  String get videoChooseTitle => pick('تعديل الفيديو', 'Edit video');
  String get videoChooseKicker => pick('اختر طريقة واحدة', 'Pick one way');
  String get videoAiTitle => pick('تعديل بالذكاء الاصطناعي', 'AI edit');
  String get videoManualTitle => pick('تعديل بنفسك', 'Edit yourself');
  String get videoAiCost => pick('برو', 'Pro');
  String get videoManualCost => pick('متاح', 'Included');
  String get videoAiSub =>
      pick('نكتب الإعلان والتعليق الصوتي', 'We write the ad and the voiceover');
  String get videoManualSub =>
      pick('قص، كتابة، وسرعة — الاستخدام عند الحفظ', 'Trim, text, and speed — counted when you save');
  String get videoPick => pick('اختر فيديو', 'Choose a video');
  String get videoGenerate => pick('ولّد واحفظ', 'Generate and save');
  String get videoSave => pick('احفظ الإعلان', 'Save ad');
  String get videoSaved => pick('انحفظ في إعلاناتي', 'Saved to My Ads');
  String get videoTrim => pick('القص', 'Trim');
  String get videoStart => pick('البداية', 'Start');
  String get videoEnd => pick('النهاية', 'End');
  String get videoText => pick('الكتابة على الفيديو', 'Text on the video');
  String get videoPosition => pick('مكان الكتابة', 'Text position');
  String get videoTop => pick('فوق', 'Top');
  String get videoMiddle => pick('وسط', 'Middle');
  String get videoBottom => pick('تحت', 'Bottom');
  String get videoColor => pick('لون الكتابة', 'Text color');
  String get videoSpeed => pick('السرعة', 'Speed');
  String get videoMute => pick('كتم الصوت', 'Mute');
  String get videoVolume => pick('مستوى الصوت', 'Volume');
  String get videoAiFailed => pick(
    'تعديل الذكاء ما اشتغل. ما انحسب من استخدامك.',
    'The AI edit did not work. Your meter was not used.',
  );
  String get videoExportFailed => pick(
    'ما قدرنا نحفظ الفيديو. ما انحسب من استخدامك.',
    'The video could not be saved. Your meter was not used.',
  );
  String get videoPlayback => pick('العرض', 'Playback');
  String get videoNoFile =>
      pick('اختر فيديو عشان تشوف المعاينة', 'Choose a video to preview it');
  String get orVideo => pick('أو اختر فيديو', 'Or choose a video');

  String get plansHeadline =>
      pick(AppStrings.plansHeadline, 'Upgrade your plan');
  String get plansSub => pick(
    AppStrings.plansSub,
    'Each plan has a monthly usage meter. Yearly billing saves two months.',
  );
  List<String> get freeFeatures => english
      ? const [
          'Standard monthly usage',
          'A small LAQTA watermark on the ad',
          'Photo ads and basic manual video editing',
        ]
      : AppStrings.freeFeatures;
  List<String> get proFeatures => english
      ? const [
          'Larger monthly usage',
          'No LAQTA watermark',
          'AI video editing and a faster model',
          'Studio backgrounds and saved store profile',
        ]
      : AppStrings.proFeatures;
  List<String> get premiumFeatures => english
      ? const [
          'Highest monthly usage',
          'No LAQTA watermark',
          'Strongest AI and priority speed',
          'Niche templates, studio backgrounds, and store profile',
          'AI video editing',
        ]
      : AppStrings.premiumFeatures;
  String get topUpOffer => pick(AppStrings.topUpOffer, 'Extra usage = 9 SAR');
  String get topUpHint => pick(
    AppStrings.topUpHint,
    'Adds to your balance and is not reset with the month',
  );
  String get watermarkNote => pick(
    'برو وبريميوم يشيلون العلامة',
    'Pro and Premium remove this',
  );
  String get hookLabel => pick('هوك ٣ ثوانٍ', '3-second hook');
  List<String> get hooks => english
      ? const [
          'Today’s deal…',
          'For sale at a snap price…',
          'Very clean and ready…',
          'Before it’s gone…',
        ]
      : const [
          'فرصة اليوم…',
          'للبيع بسعر لقطة…',
          'نظيف جداً وجاهز…',
          'قبل ما يروح…',
        ];

  String useLabel(String kind) => switch (kind) {
    'photo' => usePhoto,
    'videoAi' => useVideoAi,
    'videoManual' => useVideoManual,
    _ => kind,
  };
}
