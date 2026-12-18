import 'dart:typed_data';

import 'package:laqta/features/video_captions/video_media_stub.dart'
    if (dart.library.io) 'package:laqta/features/video_captions/video_media_io.dart'
    if (dart.library.js_interop) 'package:laqta/features/video_captions/video_media_web.dart'
    as impl;
import 'package:laqta/features/video_captions/video_media_types.dart';

export 'package:laqta/features/video_captions/video_media_types.dart';

Future<List<Uint8List>> extractClipFrames(String src) => impl.extractClipFrames(src);

Future<ExportedClip> exportEditedClip(VideoExportRequest request) =>
    impl.exportEditedClip(request);

Future<void> deliverClip(ExportedClip clip) => impl.deliverClip(clip);
