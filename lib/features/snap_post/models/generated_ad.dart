import 'package:laqta/core/l10n/ad_locale.dart';

/// Result of POST /v1/ads/generate (snake_case JSON from the proxy).
class GeneratedAd {
  const GeneratedAd({
    required this.title,
    required this.description,
    required this.hashtags,
    this.suggestedPrice,
    this.bestTime,
    this.source,
    this.currency = 'SAR',
  });

  final String title;
  final String description;
  final List<String> hashtags;
  final int? suggestedPrice;
  final String? bestTime;

  /// "gemini" or "demo" (proxy running without a key).
  final String? source;

  /// Currency the price was written in, such as SAR or AED.
  final String currency;

  bool get isDemo => source == 'demo';

  String get hashtagLine =>
      hashtags.map((t) => t.startsWith('#') ? t : '#$t').join(' ');

  /// Text that goes to clipboard / share sheet.
  String toShareText() {
    final b = StringBuffer()
      ..writeln(title)
      ..writeln()
      ..writeln(description);
    if (suggestedPrice != null) {
      b
        ..writeln()
        ..writeln(priceLine(suggestedPrice!, currency, english: false));
    }
    if (hashtags.isNotEmpty) {
      b
        ..writeln()
        ..writeln(hashtagLine);
    }
    return b.toString().trim();
  }

  factory GeneratedAd.fromJson(Map<String, dynamic> json) {
    final tags = json['hashtags'];
    final price = json['suggested_price'];
    return GeneratedAd(
      title: (json['title'] as String? ?? '').trim(),
      description: (json['description'] as String? ?? '').trim(),
      hashtags: tags is List
          ? tags.map((e) => e.toString()).toList()
          : const [],
      suggestedPrice: price is num ? price.round() : null,
      bestTime: json['best_time'] as String?,
      source: json['source'] as String?,
      currency: normalizeCurrency(json['currency'] as String?),
    );
  }

  Map<String, dynamic> toJson() => {
    'title': title,
    'description': description,
    'hashtags': hashtags,
    'suggested_price': suggestedPrice,
    'best_time': bestTime,
    'source': source,
    'currency': currency,
  };
}
