import 'package:flutter/services.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/features/snap_post/ready_post_page.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a canned product ad so a new user can see the result without a photo.
/// This preview does not use the monthly meter.
Future<void> openExampleAd(BuildContext context) async {
  final data = await rootBundle.load('assets/demo/controller-hero.jpg');
  final bytes = data.buffer.asUint8List();
  if (!context.mounted) return;
  final english = Copy.of(context).english;
  final ad = GeneratedAd(
    title: english ? 'Original Sony controller' : 'يد سوني أصلية',
    description: english
        ? 'Clean original controller, light use. Ready to play. Message me to buy.'
        : 'للبيع يد سوني أصلية نظيفة، استخدامها خفيف وجاهزة للعب. راسلني للشراء.',
    hashtags: english
        ? const ['PlayStation', 'Controller', 'ForSale']
        : const ['سوني', 'بلايستيشن', 'حراج'],
    suggestedPrice: 180,
    bestTime: english ? 'Today 6–9 pm' : 'اليوم 6–9 مساءً',
    source: 'example',
  );
  if (!context.mounted) return;
  await Navigator.of(context).pushNamed(
    AppRoutes.post,
    arguments: ReadyPostArgs(
      ad: ad,
      platform: 'haraj',
      tone: 'saudi',
      imageBytes: bytes,
    ),
  );
}
