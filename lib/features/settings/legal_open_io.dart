import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('com.laqta.app/platform_post');

Future<void> openExternal(String url) async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<bool>('open', {
      'packages': <String>[],
      'url': url,
    });
  } on Object {
    // Tests and desktops have no browser channel.
  }
}
