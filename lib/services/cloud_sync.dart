import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/services/auth_service.dart';
import 'package:laqta/services/history_service.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:laqta/services/settings_service.dart';

/// Syncs ads metadata, the store profile, and dialect/currency for a signed-in user.
/// Large photos stay on the device. A thumbnail is uploaded only when it is small.
class CloudSync extends ChangeNotifier {
  CloudSync({
    required this.auth,
    required this.history,
    required this.profile,
    required this.settings,
    FirebaseFirestore? firestore,
  }) : _db = firestore;

  final AuthService auth;
  final HistoryService history;
  final ProfileService profile;
  final SettingsService settings;
  final FirebaseFirestore? _db;

  bool synced = false;
  String? message;
  Timer? _debounce;
  bool _busy = false;
  bool _applying = false;

  void start() {
    auth.addListener(_onAuth);
    history.addListener(_schedule);
    profile.addListener(_schedule);
    settings.addListener(_schedule);
    if (auth.isSignedIn) unawaited(pull());
  }

  void _onAuth() {
    if (auth.isSignedIn) {
      unawaited(pull());
    } else {
      synced = false;
      message = null;
      notifyListeners();
    }
  }

  void _schedule() {
    if (_applying || !auth.isSignedIn) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      unawaited(push());
    });
  }

  FirebaseFirestore? get _firestore {
    if (_db != null) return _db;
    try {
      return FirebaseFirestore.instance;
    } on Object {
      return null;
    }
  }

  String? get _uid {
    final user = auth.user;
    if (user == null || user.isAnonymous) return null;
    return user.uid;
  }

  Future<void> pull() async {
    final uid = _uid;
    final db = _firestore;
    if (uid == null || db == null || _busy) return;
    _busy = true;
    try {
      final userRef = db.collection('users').doc(uid);
      final snap = await userRef.get();
      final ads = await userRef.collection('ads').get();
      _applying = true;
      if (snap.exists) {
        final data = snap.data() ?? {};
        final dialect = data['dialect'] as String?;
        final currency = data['currency'] as String?;
        if (dialect != null && dialect.isNotEmpty) {
          await settings.setAdDialect(dialect);
        }
        if (currency != null && currency.isNotEmpty) {
          await settings.setAdCurrency(currency);
        }
        final shop = data['profile'];
        if (shop is Map && profile.profile.isEmpty) {
          await profile.save(
            ShopProfile(
              name: '${shop['name'] ?? ''}',
              city: '${shop['city'] ?? ''}',
              phone: '${shop['phone'] ?? ''}',
              activity: '${shop['activity'] ?? ''}',
              tagline: '${shop['tagline'] ?? ''}',
            ),
          );
        }
      }
      if (ads.docs.isNotEmpty) {
        final localIds = history.items.map((e) => e.id).toSet();
        final merged = [...history.items];
        for (final doc in ads.docs) {
          if (localIds.contains(doc.id)) continue;
          final data = doc.data();
          merged.add(
            HistoryEntry(
              id: doc.id,
              createdAt: DateTime.fromMillisecondsSinceEpoch(
                (data['createdAt'] as num?)?.toInt() ?? 0,
              ),
              platform: '${data['platform'] ?? 'haraj'}',
              tone: '${data['tone'] ?? 'saudi'}',
              ad: GeneratedAd(
                title: '${data['title'] ?? ''}',
                description: '${data['description'] ?? ''}',
                hashtags: [
                  for (final tag in (data['hashtags'] as List? ?? const []))
                    '$tag',
                ],
                suggestedPrice: (data['price'] as num?)?.toInt(),
                currency: '${data['currency'] ?? 'SAR'}',
              ),
              thumbBase64: data['thumb'] is String ? data['thumb'] as String : null,
              kind: data['kind'] == 'video' ? 'video' : 'photo',
            ),
          );
        }
        merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        await history.replaceAll(merged);
      }
      synced = true;
      message = null;
      await push();
    } on Object {
      synced = false;
      message = 'تعذّرت المزامنة الآن. بياناتك محفوظة على جهازك.';
    } finally {
      _applying = false;
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> push() async {
    final uid = _uid;
    final db = _firestore;
    if (uid == null || db == null) return;
    try {
      final userRef = db.collection('users').doc(uid);
      final shop = profile.profile;
      await userRef.set({
        'dialect': settings.adDialect,
        'currency': settings.adCurrency,
        'profile': {
          'name': shop.name,
          'phone': shop.phone,
          'tagline': shop.tagline,
          'city': shop.city,
          'activity': shop.activity,
        },
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      }, SetOptions(merge: true));
      final batch = db.batch();
      for (final entry in history.items.take(20)) {
        final thumb = entry.thumbBase64;
        batch.set(userRef.collection('ads').doc(entry.id), {
          'title': entry.ad.title,
          'description': entry.ad.description,
          'price': entry.ad.suggestedPrice,
          'hashtags': entry.ad.hashtags,
          'currency': entry.ad.currency,
          'dialect': settings.adDialect,
          'platform': entry.platform,
          'tone': entry.tone,
          'kind': entry.kind,
          'createdAt': entry.createdAt.millisecondsSinceEpoch,
          if (thumb != null && thumb.length < 80000) 'thumb': thumb,
        });
      }
      await batch.commit();
      synced = true;
      message = null;
    } on Object {
      synced = false;
      message = 'تعذّرت المزامنة الآن. بياناتك محفوظة على جهازك.';
    }
    notifyListeners();
  }
}
