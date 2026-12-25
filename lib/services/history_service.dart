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
    this.imageBase64,
    this.kind = 'photo',
  });

  final String id;
  final DateTime createdAt;
  final String platform;
  final String tone;
  final GeneratedAd ad;

  /// ~120px PNG. Always written for new photos so old cards stay small.
  final String? thumbBase64;

  /// Optional larger photo (original when it is already small, otherwise a
  /// card-sized PNG). Absent on history saved before this field existed.
  final String? imageBase64;

  /// `photo` or `video`. Old history has no field and stays a photo.
  final String kind;

  Uint8List? get thumbBytes => _decode(thumbBase64);

  /// Photo for a tall card: the stored larger image when one exists, else the
  /// thumbnail. A bad blob falls through instead of dropping the whole entry.
  Uint8List? get previewBytes => _decode(imageBase64) ?? thumbBytes;

  static Uint8List? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } on Object {
      return null;
    }
  }

  HistoryEntry copyWith({GeneratedAd? ad}) => HistoryEntry(
    id: id,
    createdAt: createdAt,
    platform: platform,
    tone: tone,
    ad: ad ?? this.ad,
    thumbBase64: thumbBase64,
    imageBase64: imageBase64,
    kind: kind,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'created_at': createdAt.millisecondsSinceEpoch,
    'platform': platform,
    'tone': tone,
    'ad': ad.toJson(),
    'thumb': thumbBase64,
    if (imageBase64 != null) 'image': imageBase64,
    if (kind != 'photo') 'kind': kind,
  };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
    id: j['id'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(j['created_at'] as int),
    platform: j['platform'] as String,
    tone: j['tone'] as String,
    ad: GeneratedAd.fromJson(Map<String, dynamic>.from(j['ad'] as Map)),
    thumbBase64: j['thumb'] is String ? j['thumb'] as String : null,
    imageBase64: j['image'] is String ? j['image'] as String : null,
    kind: j['kind'] == 'video' ? 'video' : 'photo',
  );
}

/// Local history of generated posts (SharedPreferences, newest first, capped).
class HistoryService extends ChangeNotifier {
  HistoryService(
    this._prefs, {
    this.maxItems = 20,
    Future<String?> Function(Uint8List bytes)? thumbnailer,
    Future<String?> Function(Uint8List bytes)? cardEncoder,
  }) : _thumbnailer = thumbnailer ?? _thumb,
       _cardEncoder = cardEncoder ?? _card {
    _load();
  }

  static const _key = 'history_v1';
  final SharedPreferences _prefs;
  final int maxItems;
  final Future<String?> Function(Uint8List bytes) _thumbnailer;
  final Future<String?> Function(Uint8List bytes) _cardEncoder;

  /// Original photos at or under this size are stored as-is for the tall card.
  /// Larger shots keep the thumbnail plus a card PNG only when that PNG is small.
  static const maxStoredOriginal = 64 * 1024;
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
    String kind = 'photo',
  }) async {
    String? imageB64;
    if (imageBytes != null && imageBytes.length <= maxStoredOriginal) {
      imageB64 = base64Encode(imageBytes);
    } else if (imageBytes != null) {
      imageB64 = await _cardEncoder(imageBytes);
    }
    final entry = HistoryEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      createdAt: DateTime.now(),
      platform: platform,
      tone: tone,
      ad: ad,
      thumbBase64: imageBytes == null ? null : await _thumbnailer(imageBytes),
      imageBase64: imageB64,
      kind: kind,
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

  /// Replace local history after a cloud hydrate. Media stays as stored.
  Future<void> replaceAll(List<HistoryEntry> items) async {
    _items = items.take(maxItems).toList();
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

  /// Larger PNG for the home card. Skipped when it is not actually bigger than
  /// the thumbnail or when the PNG would bloat saved history.
  static Future<String?> _card(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 640);
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      final width = frame.image.width;
      final height = frame.image.height;
      frame.image.dispose();
      codec.dispose();
      if (data == null || (width <= 200 && height <= 200)) return null;
      final encoded = base64Encode(data.buffer.asUint8List());
      if (encoded.length > 120000) return null;
      return encoded;
    } on Object {
      return null;
    }
  }
}
