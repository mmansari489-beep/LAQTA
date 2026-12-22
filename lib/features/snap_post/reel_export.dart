import 'dart:typed_data';

import 'package:laqta/features/snap_post/reel_export_stub.dart'
    if (dart.library.js_interop) 'package:laqta/features/snap_post/reel_export_web.dart'
    as impl;

Future<void> exportProductReel({
  required Uint8List image,
  required String title,
  required String price,
}) => impl.exportProductReel(image: image, title: title, price: price);

bool get reelExportSupported => impl.reelExportSupported;
