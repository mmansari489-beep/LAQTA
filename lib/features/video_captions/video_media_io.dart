import 'dart:io';

import 'package:flutter/services.dart';
import 'package:laqta/features/video_captions/video_media_types.dart';
import 'package:share_plus/share_plus.dart';

const _channel = MethodChannel('com.laqta.app/video_edit');

Future<List<Uint8List>> extractClipFrames(String src) async {
  if (!Platform.isAndroid) return const [];
  try {
    final raw = await _channel.invokeMethod<List<dynamic>>('frames', {'path': src});
    if (raw == null) return const [];
    return [
      for (final item in raw)
        if (item is Uint8List) item,
    ];
  } on Object {
    return const [];
  }
}

Future<ExportedClip> exportEditedClip(VideoExportRequest request) async {
  if (!Platform.isAndroid) {
    throw UnsupportedError('export');
  }
  final path = await _channel.invokeMethod<String>('export', {
    'path': request.src,
    'start': request.start,
    'end': request.end,
    'speed': request.speed,
    'muted': request.muted || request.volume <= 0,
    'text': request.hook.isEmpty ? request.text : '${request.hook}\n${request.text}',
  });
  if (path == null || path.isEmpty) {
    throw UnsupportedError('export');
  }
  return ExportedClip(
    bytes: await File(path).readAsBytes(),
    mime: 'video/mp4',
    name: 'laqta-edit.mp4',
  );
}

Future<void> deliverClip(ExportedClip clip) async {
  final dir = Directory.systemTemp;
  final file = File('${dir.path}/${clip.name}');
  await file.writeAsBytes(clip.bytes, flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
}
