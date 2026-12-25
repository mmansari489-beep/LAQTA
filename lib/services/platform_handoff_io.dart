import 'dart:io';

import 'package:flutter/services.dart';
import 'package:laqta/services/platform_targets.dart';

const _channel = MethodChannel('com.laqta.app/platform_post');

/// Android: copy already happened. Attach the photo through the app's share
/// intent when that app accepts one, otherwise just open the app (or its site).
///
/// Other IO targets (tests, desktop) do not launch anything.
Future<bool> handoffPlatform({
  required PlatformTarget target,
  required String text,
  Uint8List? imageBytes,
}) async {
  if (!Platform.isAndroid) return false;
  final url = platformOpenUrl(target, text);
  try {
    final image = imageBytes;
    if (target.carriesImage && image != null && image.isNotEmpty) {
      final shared = await _channel.invokeMethod<bool>('share', {
        'packages': target.packages,
        'text': text,
        'image': image,
        'mime': imageMime(image),
      });
      if (shared == true) return true;
    }
    final opened = await _channel.invokeMethod<bool>('open', {
      'packages': target.packages,
      'url': url,
    });
    return opened == true;
  } on Object {
    return false;
  }
}
