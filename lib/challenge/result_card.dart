import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../app/theme.dart';
import 'challenge.dart';

Future<Uint8List?> renderResultCard({
  required String challengeName,
  required int score,
  required Challenge challenge,
  Uint8List? picture,
  String? verdict,
}) async {
  const w = 1080.0, h = 1920.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
  c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..color = OrbitColors.space,
  );
  c.drawCircle(
    const Offset(w / 2, 720),
    760,
    Paint()
      ..shader = ui.Gradient.radial(const Offset(w / 2, 720), 760, [
        OrbitColors.glowDeep.withValues(alpha: 0.35),
        OrbitColors.space.withValues(alpha: 0),
      ]),
  );

  void text(
    String s,
    double y, {
    double size = 48,
    FontWeight weight = FontWeight.w600,
    Color color = OrbitColors.text,
    double spacing = 0,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: spacing,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: w - 160);
    tp.paint(c, Offset((w - tp.width) / 2, y));
  }

  text('RETROVA', 120, size: 40, spacing: 18, color: OrbitColors.textDim);

  const box = Rect.fromLTWH(120, 240, w - 240, 720);
  if (picture != null) {
    final codec = await ui.instantiateImageCodec(picture);
    final img = (await codec.getNextFrame()).image;
    final scale = (box.width / img.width).clamp(0.0, box.height / img.height);
    final dw = img.width * scale, dh = img.height * scale;
    final dst = Rect.fromLTWH(
      box.center.dx - dw / 2,
      box.center.dy - dh / 2,
      dw,
      dh,
    );
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(dst, const Radius.circular(36)));
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.none,
    );
    c.restore();
    img.dispose();
  }

  text(
    challengeName.toUpperCase(),
    1040,
    size: 40,
    spacing: 6,
    color: OrbitColors.glow,
  );
  text(groupDigits(score), 1100, size: 200, weight: FontWeight.w800);
  text(verdict ?? 'Can you beat it?', 1360, size: 56);
  text(
    'Open Retrova and enter code',
    1600,
    size: 36,
    color: OrbitColors.textDim,
  );
  text(challenge.code, 1660, size: 72, weight: FontWeight.w700, spacing: 8);

  final image = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png?.buffer.asUint8List();
}
