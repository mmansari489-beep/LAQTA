import 'dart:typed_data';

import 'package:laqta/features/video_captions/video_media_types.dart';

Future<List<Uint8List>> extractClipFrames(String src) async => const [];

Future<ExportedClip> exportEditedClip(VideoExportRequest request) async {
  throw UnsupportedError('export');
}

Future<void> deliverClip(ExportedClip clip) async {}
