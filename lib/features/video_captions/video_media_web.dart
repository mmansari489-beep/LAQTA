import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:laqta/features/video_captions/video_media_types.dart';
import 'package:web/web.dart';

Future<List<Uint8List>> extractClipFrames(String src) async {
  final video = _open(src);
  await _event(video, 'loadedmetadata');
  final duration = video.duration;
  if (!duration.isFinite || duration <= 0) {
    throw StateError('frames');
  }
  final canvas = HTMLCanvasElement()
    ..width = 320
    ..height = 180;
  final ctx = canvas.context2D;
  final times = <double>[
    math.min(0.15, duration * 0.1),
    duration * 0.4,
    math.max(0, duration - 0.15),
  ];
  final frames = <Uint8List>[];
  for (final time in times) {
    video.currentTime = time;
    await _event(video, 'seeked');
    ctx.drawImage(video, 0, 0, 320, 180);
    final url = canvas.toDataURL('image/jpeg', 0.6.toJS);
    final comma = url.indexOf(',');
    if (comma < 0) continue;
    frames.add(base64Decode(url.substring(comma + 1)));
  }
  video.pause();
  if (frames.isEmpty) throw StateError('frames');
  return frames;
}

Future<ExportedClip> exportEditedClip(VideoExportRequest request) async {
  final video = _open(request.src);
  await _event(video, 'loadedmetadata');
  final duration = video.duration;
  final start = request.start.clamp(0, math.max(0, duration - 0.2)).toDouble();
  var end = request.end <= 0 ? duration : request.end;
  end = end.clamp(start + 0.2, duration).toDouble();
  final speed = request.speed.clamp(0.5, 2).toDouble();
  if ((end - start) / speed > 90) throw StateError('too_long');

  final size = _pixelSize(request.aspect);
  final canvas = HTMLCanvasElement()
    ..width = size.$1
    ..height = size.$2;
  final ctx = canvas.context2D;
  final stream = canvas.captureStream(24);
  final mime = _recorderMime();
  final recorder = mime == null
      ? MediaRecorder(stream)
      : MediaRecorder(stream, MediaRecorderOptions(mimeType: mime));
  final chunks = <Blob>[];
  final stopped = Completer<void>();
  recorder.addEventListener(
    'dataavailable',
    ((Event event) {
      final blob = (event as BlobEvent).data;
      if (blob.size > 0) chunks.add(blob);
    }).toJS,
  );
  recorder.addEventListener(
    'stop',
    ((Event _) {
      if (!stopped.isCompleted) stopped.complete();
    }).toJS,
  );

  video.playbackRate = speed;
  video.muted = request.muted || request.volume <= 0.01;
  video.volume = request.volume.clamp(0, 1).toDouble();
  video.currentTime = start;
  await _event(video, 'seeked');
  recorder.start(100);
  await video.play().toDart;

  Timer? ticker;
  ticker = Timer.periodic(const Duration(milliseconds: 40), (_) {
    if (video.currentTime >= end - 0.05 || video.ended) {
      ticker?.cancel();
      video.pause();
      if (recorder.state == 'recording') recorder.stop();
      return;
    }
    _paint(ctx, video, size, request, video.currentTime - start);
  });
  _paint(ctx, video, size, request, 0);
  await stopped.future.timeout(const Duration(seconds: 120));
  ticker.cancel();
  final blob = Blob(
    chunks.toJS,
    BlobPropertyBag(type: mime ?? 'video/webm'),
  );
  final bytes = await _bytes(blob);
  if (bytes.isEmpty) throw StateError('empty');
  return ExportedClip(bytes: bytes, mime: mime ?? 'video/webm', name: 'laqta-edit.webm');
}

Future<void> deliverClip(ExportedClip clip) async {
  final blob = Blob([clip.bytes.toJS].toJS, BlobPropertyBag(type: clip.mime));
  final url = URL.createObjectURL(blob);
  final anchor = document.createElement('a') as HTMLAnchorElement
    ..href = url
    ..download = clip.name;
  anchor.click();
  URL.revokeObjectURL(url);
}

HTMLVideoElement _open(String src) {
  final video = HTMLVideoElement()
    ..preload = 'auto'
    ..muted = true
    ..playsInline = true;
  final resolved = Uri.parse(src).hasScheme ? src : Uri.base.resolve(src).toString();
  if (!resolved.startsWith('blob:')) video.crossOrigin = 'anonymous';
  video.src = resolved;
  return video;
}

Future<void> _event(EventTarget target, String name) {
  final done = Completer<void>();
  late JSFunction handler;
  handler = ((Event _) {
    target.removeEventListener(name, handler);
    if (!done.isCompleted) done.complete();
  }).toJS;
  target.addEventListener(name, handler);
  return done.future.timeout(const Duration(seconds: 8));
}

(int, int) _pixelSize(String aspect) => switch (aspect) {
  '1:1' => (720, 720),
  '16:9' => (960, 540),
  _ => (540, 960),
};

String? _recorderMime() {
  const types = ['video/webm;codecs=vp8', 'video/webm'];
  for (final type in types) {
    if (MediaRecorder.isTypeSupported(type)) return type;
  }
  return null;
}

void _paint(
  CanvasRenderingContext2D ctx,
  HTMLVideoElement video,
  (int, int) size,
  VideoExportRequest request,
  double played,
) {
  final w = size.$1.toDouble();
  final h = size.$2.toDouble();
  ctx.save();
  ctx.clearRect(0, 0, w, h);
  ctx.fillStyle = '#0C234F'.toJS;
  ctx.fillRect(0, 0, w, h);
  ctx.filter = _filter(request.filter);
  ctx.translate(w / 2, h / 2);
  ctx.rotate(request.rotation * math.pi / 180);
  final vw = video.videoWidth.toDouble();
  final vh = video.videoHeight.toDouble();
  if (vw > 0 && vh > 0) {
    final rotW = request.rotation % 180 == 0 ? w : h;
    final rotH = request.rotation % 180 == 0 ? h : w;
    final scale = math.max(rotW / vw, rotH / vh);
    ctx.drawImage(video, -vw * scale / 2, -vh * scale / 2, vw * scale, vh * scale);
  }
  ctx.restore();
  final line = played < 3 && request.hook.isNotEmpty ? request.hook : request.text;
  if (line.trim().isNotEmpty) {
    ctx.fillStyle = '#F7BF2C'.toJS;
    ctx.font = '700 28px Tahoma, sans-serif';
    ctx.textAlign = 'center';
    final y = switch (request.textPosition) {
      'top' => 48.0,
      'middle' => h / 2,
      _ => h - 48,
    };
    ctx.fillText(line.trim(), w / 2, y);
  }
  if (request.watermark) {
    ctx.fillStyle = '#F7BF2C'.toJS;
    ctx.font = '700 16px Tahoma, sans-serif';
    ctx.textAlign = 'right';
    ctx.fillText('LAQTA', w - 16, 28);
  }
}

String _filter(String name) => switch (name) {
  'warm' => 'sepia(0.35) saturate(1.25)',
  'cool' => 'saturate(0.8) hue-rotate(18deg)',
  'mono' => 'grayscale(1)',
  'bright' => 'brightness(1.15)',
  _ => 'none',
};

Future<Uint8List> _bytes(Blob blob) async {
  final reader = FileReader();
  final done = Completer<Uint8List>();
  reader.addEventListener(
    'load',
    ((Event _) {
      final buffer = reader.result as JSArrayBuffer;
      done.complete(buffer.toDart.asUint8List());
    }).toJS,
  );
  reader.readAsArrayBuffer(blob);
  return done.future;
}
