import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Places the product photo on a studio background. The original photo is
/// kept intact; this does not cut the product out of its own background.
Future<Uint8List> composeOnStudio(Uint8List photo, Uint8List background) async {
  final bg = await decodeImageFromList(background);
  final fg = await decodeImageFromList(photo);
  const side = 720.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final full = const Rect.fromLTWH(0, 0, side, side);
  canvas.drawImageRect(
    bg,
    Rect.fromLTWH(0, 0, bg.width.toDouble(), bg.height.toDouble()),
    full,
    Paint(),
  );
  const pad = 56.0;
  final box = side - pad * 2;
  final scale = box / (fg.width > fg.height ? fg.width : fg.height);
  final w = fg.width * scale;
  final h = fg.height * scale;
  final dst = Rect.fromLTWH((side - w) / 2, (side - h) / 2, w, h);
  canvas.drawRRect(
    RRect.fromRectAndRadius(dst.inflate(8), const Radius.circular(18)),
    Paint()..color = const Color(0x33FFFFFF),
  );
  canvas.drawImageRect(
    fg,
    Rect.fromLTWH(0, 0, fg.width.toDouble(), fg.height.toDouble()),
    dst,
    Paint()..filterQuality = FilterQuality.high,
  );
  final image = await recorder.endRecording().toImage(side.toInt(), side.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  bg.dispose();
  fg.dispose();
  image.dispose();
  if (data == null) return photo;
  return data.buffer.asUint8List();
}
