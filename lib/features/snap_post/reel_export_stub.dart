import 'dart:typed_data';

bool get reelExportSupported => false;

Future<void> exportProductReel({
  required Uint8List image,
  required String title,
  required String price,
}) async {
  throw UnsupportedError('reel');
}
