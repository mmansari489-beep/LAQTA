import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «محلي»: the shop identity that can go into generated ads.
@immutable
class ShopProfile {
  const ShopProfile({
    this.name = '',
    this.city = '',
    this.phone = '',
    this.activity = '',
    this.tagline = '',
    this.logoBase64,
  });

  final String name;
  final String city;

  /// Phone / WhatsApp as typed by the owner.
  final String phone;

  /// One of [shopActivities] (or any free text from an older version).
  final String activity;

  /// Optional short line shown with the store on paid plans.
  final String tagline;

  /// Small compressed logo (gallery pick), kept on the device only.
  final String? logoBase64;

  bool get isEmpty =>
      name.trim().isEmpty &&
      city.trim().isEmpty &&
      phone.trim().isEmpty &&
      activity.trim().isEmpty &&
      tagline.trim().isEmpty &&
      (logoBase64 ?? '').isEmpty;

  bool get hasName => name.trim().isNotEmpty;

  Uint8List? get logoBytes {
    final b64 = logoBase64;
    if (b64 == null || b64.isEmpty) return null;
    try {
      return base64Decode(b64);
    } on FormatException {
      return null;
    }
  }

  ShopProfile copyWith({
    String? name,
    String? city,
    String? phone,
    String? activity,
    String? tagline,
    String? logoBase64,
    bool clearLogo = false,
  }) => ShopProfile(
    name: name ?? this.name,
    city: city ?? this.city,
    phone: phone ?? this.phone,
    activity: activity ?? this.activity,
    tagline: tagline ?? this.tagline,
    logoBase64: clearLogo ? null : (logoBase64 ?? this.logoBase64),
  );

  /// The optional `shop` object sent with generate requests, or null when the
  /// profile has nothing to say. Empty fields are left out and the logo is
  /// never uploaded.
  ///
  /// Backend note: the proxy may ignore this object for now; when it reads it,
  /// the keys are `name`, `city`, `phone`, `activity`.
  Map<String, dynamic>? toShopJson() {
    final m = <String, dynamic>{
      if (name.trim().isNotEmpty) 'name': name.trim(),
      if (city.trim().isNotEmpty) 'city': city.trim(),
      if (phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (activity.trim().isNotEmpty) 'activity': activity.trim(),
      if (tagline.trim().isNotEmpty) 'tagline': tagline.trim(),
    };
    return m.isEmpty ? null : m;
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'city': city,
    'phone': phone,
    'activity': activity,
    'tagline': tagline,
    if (logoBase64 != null) 'logo': logoBase64,
  };

  factory ShopProfile.fromJson(Map<String, dynamic> j) => ShopProfile(
    name: (j['name'] as String? ?? '').trim(),
    city: (j['city'] as String? ?? '').trim(),
    phone: (j['phone'] as String? ?? '').trim(),
    activity: (j['activity'] as String? ?? '').trim(),
    tagline: (j['tagline'] as String? ?? '').trim(),
    logoBase64: j['logo'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is ShopProfile &&
      other.name == name &&
      other.city == city &&
      other.phone == phone &&
      other.activity == activity &&
      other.tagline == tagline &&
      other.logoBase64 == logoBase64;

  @override
  int get hashCode => Object.hash(name, city, phone, activity, tagline, logoBase64);
}

/// Types of activity offered as chips on the profile form.
const shopActivities = [
  'بقالة وتموينات',
  'مطعم أو كافيه',
  'ملابس وأزياء',
  'عطور وتجميل',
  'جوالات وإلكترونيات',
  'قطع غيار سيارات',
  'سيارات',
  'عقار',
  'خدمات',
  'أخرى',
];

/// Stores the shop profile locally (shared_preferences). Never uploaded.
class ProfileService extends ChangeNotifier {
  ProfileService(this._prefs) {
    _profile = _load();
  }

  static const _key = 'shop_profile';
  final SharedPreferences _prefs;
  late ShopProfile _profile;

  ShopProfile get profile => _profile;
  bool get hasProfile => !_profile.isEmpty;

  /// The `shop` object for requests (null when nothing is filled in).
  Map<String, dynamic>? get shopJson => _profile.toShopJson();

  ShopProfile _load() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const ShopProfile();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return ShopProfile.fromJson(decoded);
    } on FormatException {
      // corrupted → start clean
    }
    return const ShopProfile();
  }

  Future<void> save(ShopProfile profile) async {
    _profile = profile;
    if (profile.isEmpty) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, jsonEncode(profile.toJson()));
    }
    notifyListeners();
  }

  Future<void> clear() => save(const ShopProfile());
}
