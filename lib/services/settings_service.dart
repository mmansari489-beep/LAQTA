import 'package:laqta/services/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tiny wrapper for runtime settings: proxy base URL override and the
/// first-launch flags (onboarding / shop profile prompt).
class SettingsService {
  SettingsService(this._prefs);

  static const _key = 'api_base_override';
  static const _onboardingKey = 'onboarding_done';
  static const _profilePromptKey = 'profile_prompt_done';
  final SharedPreferences _prefs;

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
