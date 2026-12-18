import 'dart:typed_data';

import 'package:laqta/services/platform_targets.dart';

/// Fallback for targets that are neither VM nor web.
Future<bool> handoffPlatform({
  required PlatformTarget target,
  required String text,
  Uint8List? imageBytes,
}) async => false;
