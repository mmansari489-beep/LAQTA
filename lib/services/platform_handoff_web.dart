import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:laqta/services/platform_targets.dart';

/// Opens the platform in a new tab during the tap.
///
/// The browser cannot attach a photo to Instagram, TikTok, Haraj, Snapchat, or
/// WhatsApp. WhatsApp's compose URL includes the ad text as the message; the
/// other links are the platforms' own home pages. The caller copies the text
/// so the owner can paste it. No ad permalink is created.
Future<bool> handoffPlatform({
  required PlatformTarget target,
  required String text,
  Uint8List? imageBytes,
}) async {
  final url = platformOpenUrl(target, text);
  try {
    globalContext.callMethod(
      'open'.toJS,
      url.toJS,
      '_blank'.toJS,
      'noopener,noreferrer'.toJS,
    );
    return true;
  } on Object {
    return false;
  }
}
