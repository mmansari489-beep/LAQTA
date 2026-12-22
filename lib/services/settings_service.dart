import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:laqta/core/l10n/ad_locale.dart';
import 'package:laqta/services/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One points deduction shown in Settings → Account.
class PointsUse {
  const PointsUse({required this.kind, required this.points, required this.atMs});

  final String kind;
  final int points;
  final int atMs;

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'points': points,
    'at': atMs,
  };

  factory PointsUse.fromJson(Map<String, dynamic> j) => PointsUse(
    kind: j['kind'] as String? ?? '',
    points: (j['points'] as num?)?.toInt() ?? 0,
    atMs: (j['at'] as num?)?.toInt() ?? 0,
  );
}

/// Runtime settings: language, theme, shop defaults, and the points log.
class SettingsService extends ChangeNotifier {
  SettingsService(this._prefs);

  static const _key = 'api_base_override';
  static const _onboardingKey = 'onboarding_done';
  static const _profilePromptKey = 'profile_prompt_done';
  static const _langKey = 'app_language';
  static const _themeKey = 'theme_dark';
  static const _notifKey = 'notifications';
  static const _adLangKey = 'default_ad_language';
  static const _currencyKey = 'default_ad_currency';
  static const _toneKey = 'default_tone';
  static const _usageKey = 'points_usage';
  final SharedPreferences _prefs;

  bool get isEnglish => language == 'en';

  /// `ar` or `en`. Arabic is the default.
  String get language {
    final v = _prefs.getString(_langKey);
    return v == 'en' ? 'en' : 'ar';
  }

  Future<void> setLanguage(String code) async {
    await _prefs.setString(_langKey, code == 'en' ? 'en' : 'ar');
    notifyListeners();
  }

  bool get dark => _prefs.getBool(_themeKey) ?? false;

  Future<void> setDark(bool value) async {
    await _prefs.setBool(_themeKey, value);
    notifyListeners();
  }

  bool get notifications => _prefs.getBool(_notifKey) ?? true;

  Future<void> setNotifications(bool value) async {
    await _prefs.setBool(_notifKey, value);
    notifyListeners();
  }

  /// Dialect of generated ad copy. Older `ar` / `en` values still load.
  String get adDialect => normalizeDialect(_prefs.getString(_adLangKey));

  /// Broad language kept for older callers: Arabic dialects stay `ar`.
  String get adLanguage {
    final dialect = adDialect;
    if (dialect.startsWith('en')) return 'en';
    if (dialect.startsWith('ar')) return 'ar';
    return dialect;
  }

  Future<void> setAdLanguage(String code) => setAdDialect(code);

  Future<void> setAdDialect(String code) async {
    await _prefs.setString(_adLangKey, normalizeDialect(code));
    notifyListeners();
  }

  String get adCurrency => normalizeCurrency(_prefs.getString(_currencyKey));

  Future<void> setAdCurrency(String code) async {
    await _prefs.setString(_currencyKey, normalizeCurrency(code));
    notifyListeners();
  }

  String get defaultTone {
    final v = _prefs.getString(_toneKey);
    return (v == 'formal' || v == 'funny') ? v! : 'saudi';
  }

  Future<void> setDefaultTone(String tone) async {
    await _prefs.setString(
      _toneKey,
      (tone == 'formal' || tone == 'funny') ? tone : 'saudi',
    );
    notifyListeners();
  }

  List<PointsUse> get usage {
    final raw = _prefs.getString(_usageKey);
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final e in list)
          if (e is Map) PointsUse.fromJson(Map<String, dynamic>.from(e)),
      ];
    } on Object {
      return const [];
    }
  }

  Future<void> recordUse(String kind, int points) async {
    final next = [
      PointsUse(kind: kind, points: points, atMs: DateTime.now().millisecondsSinceEpoch),
      ...usage,
    ].take(30).toList();
    await _prefs.setString(
      _usageKey,
      jsonEncode([for (final e in next) e.toJson()]),
    );
    notifyListeners();
  }

  String get baseUrl {
    final override = _prefs.getString(_key);
    return (override != null && override.isNotEmpty)
        ? override
        : ApiConfig.baseUrl;
  }

  bool get hasOverride => (_prefs.getString(_key) ?? '').isNotEmpty;

  Future<void> setBaseUrl(String? url) async {
    var v = (url ?? '').trim();
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    if (v.isEmpty) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, v);
    }
  }

  /// True once the 3 intro screens were finished or skipped (first launch only).
  bool get onboardingDone => _prefs.getBool(_onboardingKey) ?? false;

  Future<void> setOnboardingDone() => _prefs.setBool(_onboardingKey, true);

  /// True once the shop-profile prompt after onboarding was saved or skipped.
  bool get profilePromptDone => _prefs.getBool(_profilePromptKey) ?? false;

  Future<void> setProfilePromptDone() =>
      _prefs.setBool(_profilePromptKey, true);
}
