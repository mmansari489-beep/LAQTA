import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

bool get reelExportSupported => true;

Future<void> exportProductReel({
  required Uint8List image,
  required String title,
  required String price,
}) async {
  final blob = Blob([image.toJS].toJS);
  final url = URL.createObjectURL(blob);
  final photo = HTMLImageElement()..src = url;
  if (!photo.complete) {
    final loaded = Completer<void>();
    photo.addEventListener('load', ((Event _) => loaded.complete()).toJS);
    photo.addEventListener(
      'error',
      ((Event _) => loaded.completeError(StateError('image'))).toJS,
    );
    await loaded.future;
  }
  final canvas = HTMLCanvasElement()
    ..width = 720
    ..height = 1280;
  final ctx = canvas.context2D;
  final stream = canvas.captureStream(24);
  final mime = MediaRecorder.isTypeSupported('video/webm;codecs=vp8')
      ? 'video/webm;codecs=vp8'
      : (MediaRecorder.isTypeSupported('video/webm') ? 'video/webm' : null);
  final recorder = mime == null
      ? MediaRecorder(stream)
      : MediaRecorder(stream, MediaRecorderOptions(mimeType: mime));
  final chunks = <Blob>[];
  final stopped = Completer<void>();
  recorder.addEventListener(
    'dataavailable',
    ((Event event) {
      final part = (event as BlobEvent).data;
      if (part.size > 0) chunks.add(part);
    }).toJS,
  );
  recorder.addEventListener(
    'stop',
    ((Event _) {
      if (!stopped.isCompleted) stopped.complete();
    }).toJS,
  );
  recorder.start(100);
  const frames = 24 * 6;
  for (var i = 0; i < frames; i++) {
    final t = i / (frames - 1);
    _paint(ctx, photo, t, title, price);
    await Future<void>.delayed(const Duration(milliseconds: 42));
  }
  recorder.stop();
  await stopped.future.timeout(const Duration(seconds: 20));
  URL.revokeObjectURL(url);
  final out = Blob(chunks.toJS, BlobPropertyBag(type: mime ?? 'video/webm'));
  final href = URL.createObjectURL(out);
  final anchor = document.createElement('a') as HTMLAnchorElement
    ..href = href
    ..download = 'laqta-reel.webm';
  anchor.click();
  URL.revokeObjectURL(href);
}

void _paint(
  CanvasRenderingContext2D ctx,
  HTMLImageElement photo,
  double t,
  String title,
  String price,
) {
  ctx.fillStyle = '#0C234F'.toJS;
  ctx.fillRect(0, 0, 720, 1280);
  final scale = 1.0 + t * 0.12;
  final pan = (t - 0.5) * 36;
  final iw = photo.naturalWidth.toDouble();
  final ih = photo.naturalHeight.toDouble();
  final cover = (720 / iw > 1280 / ih) ? 720 / iw : 1280 / ih;
  final dw = iw * cover * scale;
  final dh = ih * cover * scale;
  ctx.drawImage(photo, (720 - dw) / 2 + pan, (1280 - dh) / 2, dw, dh);
  ctx.fillStyle = 'rgba(12,35,79,0.72)'.toJS;
  ctx.fillRect(0, 980, 720, 300);
  ctx.fillStyle = '#F7BF2C'.toJS;
  ctx.font = '700 42px Tahoma, sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText(title, 360, 1080);
  if (price.isNotEmpty) {
    ctx.fillStyle = '#FFFFFF'.toJS;
    ctx.font = '700 36px Tahoma, sans-serif';
    ctx.fillText(price, 360, 1140);
  }
}
