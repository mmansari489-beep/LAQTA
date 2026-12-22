import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Places the product photo on a studio background with a soft shadow,
/// a light polish, and a clean frame. The original photo is kept intact.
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
  canvas.drawRect(
    full,
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        const Offset(0, side),
        const [Color(0x33FFFFFF), Color(0x00000000), Color(0x22000000)],
        const [0, 0.45, 1],
      ),
  );
  const pad = 64.0;
  final box = side - pad * 2;
  final scale = box / (fg.width > fg.height ? fg.width : fg.height);
  final w = fg.width * scale;
  final h = fg.height * scale;
  final dst = Rect.fromLTWH((side - w) / 2, (side - h) / 2, w, h);
  final frame = RRect.fromRectAndRadius(dst.inflate(10), const Radius.circular(22));
  canvas.drawRRect(
    frame.shift(const Offset(0, 16)),
    Paint()
      ..color = const Color(0x66000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
  );
  canvas.drawRRect(frame, Paint()..color = const Color(0xF2FFFFFF));
  canvas.save();
  canvas.clipRRect(
    RRect.fromRectAndRadius(dst, const Radius.circular(16)),
  );
  canvas.drawImageRect(
    fg,
    Rect.fromLTWH(0, 0, fg.width.toDouble(), fg.height.toDouble()),
    dst,
    Paint()
      ..filterQuality = FilterQuality.high
      ..colorFilter = const ColorFilter.matrix(<double>[
        1.08, 0, 0, 0, 6,
        0, 1.08, 0, 0, 6,
        0, 0, 1.08, 0, 6,
        0, 0, 0, 1, 0,
      ]),
  );
  canvas.restore();
  final image = await recorder.endRecording().toImage(side.toInt(), side.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  bg.dispose();
  fg.dispose();
  image.dispose();
  if (data == null) return photo;
  return data.buffer.asUint8List();
}
