import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HistoryEntry {
  HistoryEntry({
    required this.id,
    required this.createdAt,
    required this.platform,
    required this.tone,
    required this.ad,
    this.thumbBase64,
  });

  final String id;
  final DateTime createdAt;
  final String platform;
  final String tone;
  final GeneratedAd ad;
  final String? thumbBase64;

  Uint8List? get thumbBytes =>
      thumbBase64 == null ? null : base64Decode(thumbBase64!);

  HistoryEntry copyWith({GeneratedAd? ad}) => HistoryEntry(
    id: id,
    createdAt: createdAt,
    platform: platform,
    tone: tone,
    ad: ad ?? this.ad,
    thumbBase64: thumbBase64,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'created_at': createdAt.millisecondsSinceEpoch,
    'platform': platform,
    'tone': tone,
    'ad': ad.toJson(),
    'thumb': thumbBase64,
  };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
    id: j['id'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(j['created_at'] as int),
    platform: j['platform'] as String,
    tone: j['tone'] as String,
    ad: GeneratedAd.fromJson(Map<String, dynamic>.from(j['ad'] as Map)),
    thumbBase64: j['thumb'] as String?,
  );
}

/// Local history of generated posts (SharedPreferences, newest first, capped).
class HistoryService extends ChangeNotifier {
  HistoryService(
    this._prefs, {
    this.maxItems = 20,
    Future<String?> Function(Uint8List bytes)? thumbnailer,
  }) : _thumbnailer = thumbnailer ?? _thumb {
    _load();
  }

  static const _key = 'history_v1';
  final SharedPreferences _prefs;
  final int maxItems;
  final Future<String?> Function(Uint8List bytes) _thumbnailer;
  List<HistoryEntry> _items = [];

  List<HistoryEntry> get items => List.unmodifiable(_items);

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return;
    try {
      final list = jsonDecode(raw) as List;
      _items = [
        for (final e in list)
          HistoryEntry.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
    } on Object {
      _items = []; // corrupted → start fresh, never crash the app
    }
  }

  Future<void> _save() =>
      _prefs.setString(_key, jsonEncode([for (final e in _items) e.toJson()]));

  Future<HistoryEntry> add({
    required String platform,
    required String tone,
    required GeneratedAd ad,
    Uint8List? imageBytes,
  }) async {
    final entry = HistoryEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      createdAt: DateTime.now(),
      platform: platform,
      tone: tone,
      ad: ad,
      thumbBase64: imageBytes == null ? null : await _thumbnailer(imageBytes),
    );
    _items = [entry, ..._items].take(maxItems).toList();
    await _save();
    notifyListeners();
    return entry;
  }

  Future<void> updateAd(String id, GeneratedAd ad) async {
    _items = [for (final e in _items) e.id == id ? e.copyWith(ad: ad) : e];
    await _save();
    notifyListeners();
  }

  Future<void> clear() async {
    _items = [];
    await _prefs.remove(_key);
    notifyListeners();
  }

  /// ~120px PNG thumbnail so history stays tiny.
  static Future<String?> _thumb(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 120);
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      return data == null ? null : base64Encode(data.buffer.asUint8List());
    } on Object {
      return null;
    }
  }
}
