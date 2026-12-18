import 'dart:typed_data';

class ExportedClip {
  const ExportedClip({required this.bytes, required this.mime, required this.name});

  final Uint8List bytes;
  final String mime;
  final String name;
}

class VideoExportRequest {
  const VideoExportRequest({
    required this.src,
    required this.start,
    required this.end,
    required this.speed,
    required this.muted,
    required this.volume,
    required this.filter,
    required this.aspect,
    required this.rotation,
    required this.text,
    required this.textPosition,
    required this.hook,
    required this.watermark,
  });

  final String src;
  final double start;
  final double end;
  final double speed;
  final bool muted;
  final double volume;
  final String filter;
  final String aspect;
  final int rotation;
  final String text;
  final String textPosition;
  final String hook;
  final bool watermark;
}
