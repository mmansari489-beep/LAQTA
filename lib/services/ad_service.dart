import 'dart:convert';
import 'dart:typed_data';

import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/features/video_captions/video_edit_plan.dart';
import 'package:laqta/services/api_client.dart';

enum EditInstruction {
  shorter('shorter'),
  stronger('stronger'),
  funnier('funnier'),
  english('english');

  const EditInstruction(this.wire);
  final String wire;
}

/// Phase 1: photo + platform + tone -> ad copy, via our proxy only.
class AdService {
  AdService(this._client);

  final ApiClient _client;

  Future<GeneratedAd> generate({
    required Uint8List image,
    required String mimeType,
    required String platform,
    required String tone,
    required PlanTier plan,
    Map<String, dynamic>? shop,
    String language = 'ar-SA',
    String currency = 'SAR',
    String? niche,
  }) async {
    final json = await _client.postJson('/v1/ads/generate', {
      'platform': platform,
      'tone': tone,
      'language': language,
      'currency': currency,
      // The proxy maps the plan to a Gemini model (stronger plan, stronger AI).
      'plan': plan.id,
      if (niche != null && niche.isNotEmpty) 'niche': niche,
      if (shop != null && shop.isNotEmpty) 'shop': shop,
      'mimeType': mimeType,
      'imageBase64': base64Encode(image),
    });
    return _parse(json);
  }

  /// Quick-edit chips: re-call the proxy with the previous result + instruction.
  /// No image is re-sent (lighter and cheaper).
  Future<GeneratedAd> edit({
    required GeneratedAd previous,
    required EditInstruction instruction,
    required String platform,
    required String tone,
    required PlanTier plan,
    String language = 'ar-SA',
    String currency = 'SAR',
  }) async {
    final json = await _client.postJson('/v1/ads/generate', {
      'platform': platform,
      'tone': tone,
      'language': language,
      'currency': currency,
      'plan': plan.id,
      'previous': {
        'title': previous.title,
        'description': previous.description,
        'hashtags': previous.hashtags,
        'suggested_price': previous.suggestedPrice,
      },
      'instruction': instruction.wire,
    });
    final ad = _parse(json);
    // Keep the price if the model dropped it on a rewrite.
    if (ad.suggestedPrice == null && previous.suggestedPrice != null) {
      return GeneratedAd(
        title: ad.title,
        description: ad.description,
        hashtags: ad.hashtags,
        suggestedPrice: previous.suggestedPrice,
        bestTime: ad.bestTime ?? previous.bestTime,
        source: ad.source,
        currency: previous.currency,
      );
    }
    return ad;
  }

  GeneratedAd _parse(Map<String, dynamic> json) {
    final ad = GeneratedAd.fromJson(json);
    if (ad.title.isEmpty || ad.description.isEmpty) {
      throw ApiException(AppStrings.errAi);
    }
    return ad;
  }

  /// AI video edit. Points are charged by the caller only after a successful export.
  Future<({GeneratedAd ad, VideoEditPlan plan})> videoEdit({
    required String mode,
    required String language,
    required String tone,
    required String platform,
    required PlanTier plan,
    String? hint,
    double? duration,
    List<Uint8List> frames = const [],
    String currency = 'SAR',
  }) async {
    final json = await _client.postJson('/v1/video/edit', {
      'mode': mode,
      'language': language,
      'currency': currency,
      'tone': tone,
      'platform': platform,
      'plan': plan.id,
      if (duration != null) 'duration': duration,
      if (hint != null && hint.isNotEmpty) 'hint': hint,
      if (frames.isNotEmpty)
        'frames': [
          for (final frame in frames)
            {'mimeType': 'image/jpeg', 'imageBase64': base64Encode(frame)},
        ],
    });
    return (ad: _parse(json), plan: VideoEditPlan.fromJson(json['edit']));
  }
}
