import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// What the body of a controller is made of. The order is part of shared
/// links: add new ones at the end.
enum SkinFinish {
  matte('Matte'),
  gloss('Glossy'),
  clear('See-Through'),
  metal('Brushed Metal'),
  pearl('Pearl'),
  glitter('Glitter'),
  carbon('Carbon'),
  wood('Wood'),
  hologram('Hologram');

  const SkinFinish(this.label);
  final String label;
}

/// What is printed on the body, in a second colour. The order is part of
/// shared links: add new ones at the end.
enum SkinPattern {
  plain('Plain'),
  fade('Fade'),
  split('Split'),
  racing('Racing'),
  rays('Rays'),
  sunset('Sunset'),
  waves('Waves'),
  halftone('Halftone'),
  checkers('Checkers'),
  camo('Pixel Camo'),
  stars('Stars'),
  grid('Neon Grid'),
  stripes('Stripes'),
  dots('Dots'),
  zigzag('Zigzag'),
  bricks('Bricks'),
  splash('Splash'),
  circuit('Circuit');

  const SkinPattern(this.label);
  final String label;

  /// These fill the body at any size.
  bool get sizeless => switch (this) {
    plain || fade || split || rays => true,
    _ => false,
  };
}

/// Prints [pattern] over [r], which is already filled with the first colour,
/// [scale] times as big and turned by [turn] degrees. Everything is measured
/// by the width, so a small preview shows the same. Sideways that would be far
/// too big.
void paintPattern(
  Canvas canvas,
  Rect r,
  SkinPattern pattern,
  Color ink, {
  double scale = 1,
  int turn = 0,
}) {
  if (pattern == SkinPattern.plain) return;
  final k = pattern.sizeless ? 1.0 : scale;
  final a = turn * math.pi / 180;
  final c = math.cos(a).abs(), d = math.sin(a).abs();
  final w = (r.width * c + r.height * d) / k;
  final h = (r.width * d + r.height * c) / k;
  final u = r.width > r.height * 1.4 ? r.height * 0.9 : r.width;
  canvas
    ..save()
    ..clipRect(r)
    ..translate(r.center.dx, r.center.dy)
    ..rotate(a)
    ..scale(k)
    ..translate(-w / 2, -h / 2);
  final area = Offset.zero & Size(w, h);
  final fill = Paint()..color = ink;
  switch (pattern) {
    case SkinPattern.plain:
      break;
    case SkinPattern.fade:
      canvas.drawRect(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-0.3, -1),
            end: const Alignment(0.3, 1),
            colors: [ink.withValues(alpha: 0), ink],
            stops: const [0.12, 0.95],
          ).createShader(area),
      );
    case SkinPattern.split:
      canvas.drawPath(
        Path()
          ..moveTo(0, h * 0.5 + w * 0.34)
          ..lineTo(w, h * 0.5 - w * 0.34)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        fill,
      );
    case SkinPattern.racing:
      // Three stripes that get thinner, leaning like a speed line.
      var x = w * 0.5;
      for (final t in const [0.17, 0.085, 0.04]) {
        canvas.drawPath(
          Path()
            ..moveTo(x + h * 0.32, 0)
            ..lineTo(x + h * 0.32 + u * t, 0)
            ..lineTo(x - h * 0.32 + u * t, h)
            ..lineTo(x - h * 0.32, h)
            ..close(),
          fill,
        );
        x += u * (t + 0.045);
      }
    case SkinPattern.rays:
      final c = Offset(w * 0.5, h * 0.56);
      final far = w + h;
      const n = 18;
      final rays = Path();
      for (var i = 0; i < n; i++) {
        final a = i * 2 * math.pi / n, b = a + math.pi / n;
        rays
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + math.cos(a) * far, c.dy + math.sin(a) * far)
          ..lineTo(c.dx + math.cos(b) * far, c.dy + math.sin(b) * far)
          ..close();
      }
      canvas.drawPath(rays, fill);
    case SkinPattern.sunset:
      final c = Offset(w * 0.5, h - u * 0.36), radius = u * 0.46;
      canvas.save();
      final slits = Path()..addRect(area);
      for (var i = 0; i < 6; i++) {
        final y = c.dy - radius * 0.1 + i * radius * 0.19;
        slits.addRect(Rect.fromLTWH(0, y, w, radius * (0.03 + i * 0.016)));
      }
      canvas.clipPath(slits..fillType = PathFillType.evenOdd);
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(ink, Colors.white, 0.25)!, ink],
          ).createShader(Rect.fromCircle(center: c, radius: radius)),
      );
      canvas.restore();
    case SkinPattern.waves:
      for (final (i, a) in const [0.3, 0.55, 1.0].indexed) {
        final y = h - u * (0.62 - i * 0.19);
        final path = Path()..moveTo(0, y);
        for (var s = 0; s <= 48; s++) {
          final t = s / 48;
          path.lineTo(
            w * t,
            y + math.sin(t * w / u * math.pi * 2.6 + i * 1.5) * u * 0.065,
          );
        }
        canvas.drawPath(
          path
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close(),
          Paint()..color = ink.withValues(alpha: a),
        );
      }
    case SkinPattern.halftone:
      final step = u / 22;
      final columns = (w / step).ceil();
      final rows = (h / (step * 0.87)).ceil() + 1;
      final dots = Path();
      for (var y = 0; y < rows; y++) {
        final t = y / rows;
        final size = step * 0.62 * math.pow(t, 1.35);
        if (size < step * 0.05) continue;
        for (var x = 0; x <= columns; x++) {
          dots.addOval(
            Rect.fromCircle(
              center: Offset(
                x * step + (y.isOdd ? step / 2 : 0),
                y * step * 0.87,
              ),
              radius: size.toDouble(),
            ),
          );
        }
      }
      canvas.drawPath(dots, fill);
    case SkinPattern.checkers:
      final cell = u / 8;
      final rows = (h / cell).ceil();
      for (var y = 0; y < rows; y++) {
        for (var x = y % 2; x * cell < w; x += 2) {
          // From the bottom edge, where the corners are.
          canvas.drawRect(
            Rect.fromLTWH(x * cell, h - (y + 1) * cell, cell, cell),
            fill,
          );
        }
      }
    case SkinPattern.camo:
      final cell = u / 26;
      final rows = (h / cell).ceil();
      double spot(int x, int y) {
        // Rows are counted from the bottom, so every height looks alike.
        final u = x * 0.31, v = y * 0.31;
        return math.sin(u * 1.3 + math.sin(v * 1.1) * 1.9) +
            math.sin(v * 1.6 + math.cos(u * 0.8) * 2.1);
      }
      final deep = Paint()..color = Color.lerp(ink, Colors.black, 0.35)!;
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x * cell < w; x++) {
          final s = spot(x, y);
          if (s < 0.25) continue;
          canvas.drawRect(
            Rect.fromLTWH(x * cell, h - (y + 1) * cell, cell + 0.5, cell + 0.5),
            s > 1.15 ? deep : fill,
          );
        }
      }
    case SkinPattern.stars:
      final random = math.Random(11);
      final placed = <(Offset, double)>[];
      final p = u / 130;
      final most = (46 * w / u).round();
      for (var i = 0; i < most * 6 && placed.length < most; i++) {
        final size = const [1, 1, 1, 2, 2, 3][random.nextInt(6)] * p;
        final at = Offset(
          random.nextDouble() * w,
          h - random.nextDouble() * u * 2.2,
        );
        if (placed.any((o) => (o.$1 - at).distance < (o.$2 + size) * 6)) {
          continue;
        }
        placed.add((at, size));
        canvas
          ..drawRect(
            Rect.fromCenter(center: at, width: size * 5, height: size),
            fill,
          )
          ..drawRect(
            Rect.fromCenter(center: at, width: size, height: size * 5),
            fill,
          )
          ..drawRect(
            Rect.fromCenter(center: at, width: size * 2.6, height: size * 2.6),
            fill,
          );
      }
    case SkinPattern.grid:
      // A floor that runs to the horizon.
      final top = h - u * 0.8;
      final line = Paint()
        ..color = ink
        ..strokeWidth = math.max(0.8, u / 260);
      canvas.drawRect(
        Rect.fromLTRB(0, top, w, h),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [ink.withValues(alpha: 0.42), ink.withValues(alpha: 0)],
          ).createShader(Rect.fromLTRB(0, top, w, h)),
      );
      for (var i = 0; i <= 9; i++) {
        final y = top + (h - top) * math.pow(i / 9, 2.1);
        canvas.drawLine(Offset(0, y), Offset(w, y), line);
      }
      final sides = (14 * w / u).ceil();
      for (var i = -sides; i <= sides; i++) {
        canvas.drawLine(
          Offset(w / 2 + i * u * 0.055, top),
          Offset(w / 2 + i * u * 0.3, h),
          line,
        );
      }
    case SkinPattern.stripes:
      final step = u / 9;
      final bars = Path();
      for (var x = 0.0; x < w; x += step * 2) {
        bars.addRect(Rect.fromLTWH(x, 0, step, h));
      }
      canvas.drawPath(bars, fill);
    case SkinPattern.dots:
      final step = u / 9;
      final dots = Path();
      for (var y = 0; y * step * 0.87 < h + step; y++) {
        for (var x = 0; x * step < w + step; x++) {
          dots.addOval(
            Rect.fromCircle(
              center: Offset(
                x * step + (y.isOdd ? step / 2 : 0),
                h - y * step * 0.87,
              ),
              radius: step * 0.24,
            ),
          );
        }
      }
      canvas.drawPath(dots, fill);
    case SkinPattern.zigzag:
      final step = u / 10;
      final line = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = step * 0.42
        ..strokeJoin = StrokeJoin.miter;
      for (var y = h + step; y > -step; y -= step * 1.3) {
        final p = Path()..moveTo(-step, y);
        for (var x = 0; (x - 1) * step < w + step; x++) {
          p.lineTo(x * step, y - (x.isEven ? step * 0.8 : 0));
        }
        canvas.drawPath(p, line);
      }
    case SkinPattern.bricks:
      final tall = u / 12, wide = tall * 2.1, gap = tall * 0.14;
      final walls = Path();
      for (var y = 0; y * tall < h; y++) {
        for (var x = -1; x * wide < w; x++) {
          walls.addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                x * wide + (y.isOdd ? wide / 2 : 0) + gap / 2,
                h - (y + 1) * tall + gap / 2,
                wide - gap,
                tall - gap,
              ),
              Radius.circular(tall * 0.1),
            ),
          );
        }
      }
      canvas.drawPath(walls, fill);
    case SkinPattern.splash:
      final random = math.Random(21);
      final drops = Path();
      final placed = <(Offset, double)>[];
      final most = (11 * w / u * math.max(1, h / u)).round();
      for (var i = 0; i < most * 8 && placed.length < most; i++) {
        final at = Offset(random.nextDouble() * w, random.nextDouble() * h);
        final size = u * (0.03 + random.nextDouble() * 0.075);
        if (placed.any((o) => (o.$1 - at).distance < (o.$2 + size) * 1.9)) {
          continue;
        }
        placed.add((at, size));
        // A round blot with soft fingers, and drops that flew further.
        final arms = 6 + random.nextInt(3);
        final blot = Path()..addOval(Rect.fromCircle(center: at, radius: size));
        for (var k = 0; k < arms; k++) {
          final a = k * 2 * math.pi / arms + random.nextDouble() * 0.6;
          final out = Offset(math.cos(a), math.sin(a));
          final far = size * (1.05 + random.nextDouble() * 0.45);
          final tip = size * (0.16 + random.nextDouble() * 0.14);
          final side = Offset(-out.dy, out.dx);
          final near = at + out * size * 0.7, end = at + out * far;
          blot
            ..addPath(
              Path()
                ..moveTo(
                  (near + side * tip * 1.7).dx,
                  (near + side * tip * 1.7).dy,
                )
                ..lineTo((end + side * tip).dx, (end + side * tip).dy)
                ..lineTo((end - side * tip).dx, (end - side * tip).dy)
                ..lineTo(
                  (near - side * tip * 1.7).dx,
                  (near - side * tip * 1.7).dy,
                )
                ..close(),
              Offset.zero,
            )
            ..addOval(Rect.fromCircle(center: end, radius: tip));
          if (random.nextBool()) {
            blot.addOval(
              Rect.fromCircle(
                center: at + out * (far + tip * (2.2 + random.nextDouble())),
                radius: tip * 0.6,
              ),
            );
          }
        }
        drops.addPath(blot, Offset.zero);
      }
      canvas.drawPath(drops, fill);
    case SkinPattern.circuit:
      final random = math.Random(4);
      final cell = u / 15;
      final line = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.16
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      final columns = (w / cell).ceil(), rows = (h / cell).ceil();
      final taken = <int>{};
      for (var i = 0; i < columns * rows ~/ 5; i++) {
        var x = random.nextInt(columns + 1), y = random.nextInt(rows + 1);
        if (!taken.add(y * 1000 + x)) continue;
        final p = Path()..moveTo(x * cell, y * cell);
        final from = Offset(x * cell, y * cell);
        var dir = random.nextInt(4);
        var length = 0;
        for (var s = 0; s < 7; s++) {
          if (random.nextInt(3) == 0) dir = (dir + random.nextInt(3)) % 4;
          final nx = x + const [1, 0, -1, 0][dir];
          final ny = y + const [0, 1, 0, -1][dir];
          if (!taken.add(ny * 1000 + nx)) break;
          x = nx;
          y = ny;
          length++;
          p.lineTo(x * cell, y * cell);
        }
        if (length < 2) continue;
        canvas.drawPath(p, line);
        for (final end in [from, Offset(x * cell, y * cell)]) {
          canvas.drawCircle(end, cell * 0.22, fill);
        }
      }
  }
  canvas.restore();
}

/// The surface on top of colour and pattern.
void paintFinish(Canvas canvas, Rect r, SkinFinish finish) {
  final w = r.width, h = r.height;
  canvas.save();
  canvas.clipRect(r);
  switch (finish) {
    case SkinFinish.clear:
      break;
    case SkinFinish.matte:
      final random = math.Random(3);
      final light = <Offset>[], dark = <Offset>[];
      final count = (w * h / 70).clamp(60, 2600).toInt();
      for (var i = 0; i < count; i++) {
        (i.isEven ? light : dark).add(
          Offset(
            r.left + random.nextDouble() * w,
            r.top + random.nextDouble() * h,
          ),
        );
      }
      final grain = Paint()..strokeWidth = 1.1;
      canvas
        ..drawPoints(
          ui.PointMode.points,
          light,
          grain..color = Colors.white.withValues(alpha: 0.07),
        )
        ..drawPoints(
          ui.PointMode.points,
          dark,
          grain..color = Colors.black.withValues(alpha: 0.08),
        );
    case SkinFinish.gloss:
      canvas.drawPath(
        Path()
          ..moveTo(r.left, r.top)
          ..lineTo(r.left + w * 0.78, r.top)
          ..quadraticBezierTo(
            r.left + w * 0.42,
            r.top + h * 0.42,
            r.left,
            r.top + h * 0.62,
          )
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.34),
              Colors.white.withValues(alpha: 0.03),
            ],
          ).createShader(r),
      );
      canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.10),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.20),
            ],
            stops: const [0, 0.35, 1],
          ).createShader(r),
      );
    case SkinFinish.metal:
      canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-1, -0.5),
            end: const Alignment(1, 0.5),
            colors: [
              Colors.black.withValues(alpha: 0.20),
              Colors.white.withValues(alpha: 0.30),
              Colors.black.withValues(alpha: 0.10),
              Colors.white.withValues(alpha: 0.20),
              Colors.black.withValues(alpha: 0.24),
            ],
            stops: const [0, 0.28, 0.52, 0.74, 1],
          ).createShader(r),
      );
      final random = math.Random(5);
      final line = Paint()..strokeWidth = 0.7;
      for (var y = r.top; y < r.bottom; y += 1.6) {
        final v = random.nextDouble() - 0.5;
        final from = r.left - random.nextDouble() * w * 0.5;
        canvas.drawLine(
          Offset(from, y),
          Offset(from + w * (0.8 + random.nextDouble()), y),
          line
            ..color = (v > 0 ? Colors.white : Colors.black).withValues(
              alpha: v.abs() * 0.22,
            ),
        );
      }
    case SkinFinish.pearl:
      canvas.drawRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment(-1, -0.9),
            end: Alignment(1, 0.9),
            colors: [
              Color(0x66FFB3DC),
              Color(0x66FFF1B8),
              Color(0x66B5FFE3),
              Color(0x66A9D4FF),
              Color(0x66D9B8FF),
              Color(0x66FFB3DC),
            ],
          ).createShader(r),
      );
      canvas.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.5, -0.7),
            radius: 1.1,
            colors: [
              Colors.white.withValues(alpha: 0.32),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(r),
      );
    case SkinFinish.glitter:
      final random = math.Random(9);
      final count = (w * h / 90).clamp(200, 2600).toInt();
      final speck = Paint();
      for (var i = 0; i < count; i++) {
        final at = Offset(
          r.left + random.nextDouble() * w,
          r.top + random.nextDouble() * h,
        );
        final tint = HSVColor.fromAHSV(
          0.15 + random.nextDouble() * 0.6,
          random.nextDouble() * 360,
          0.25,
          1,
        ).toColor();
        canvas.drawCircle(
          at,
          0.4 + random.nextDouble() * 0.8,
          speck..color = tint,
        );
      }
      for (var i = 0; i < count ~/ 60; i++) {
        final at = Offset(
          r.left + random.nextDouble() * w,
          r.top + random.nextDouble() * h,
        );
        final s = 2 + random.nextDouble() * 3.5;
        canvas.drawPath(
          Path()
            ..moveTo(at.dx, at.dy - s)
            ..quadraticBezierTo(at.dx, at.dy, at.dx + s, at.dy)
            ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + s)
            ..quadraticBezierTo(at.dx, at.dy, at.dx - s, at.dy)
            ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - s),
          speck..color = Colors.white.withValues(alpha: 0.8),
        );
      }
    case SkinFinish.carbon:
      const cell = 7.0;
      final light = Path(), dark = Path();
      for (var y = 0; y * cell < h; y++) {
        for (var x = 0; x * cell < w; x++) {
          ((x + y) % 4 < 2 ? light : dark).addRect(
            Rect.fromLTWH(
              r.left + x * cell,
              r.top + y * cell,
              cell - 0.8,
              cell - 0.8,
            ),
          );
        }
      }
      canvas
        ..drawRect(r, Paint()..color = const Color(0x59000000))
        ..drawPath(light, Paint()..color = const Color(0x24FFFFFF))
        ..drawPath(dark, Paint()..color = const Color(0x3D000000))
        ..drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: const Alignment(-1, -0.8),
              end: const Alignment(1, 0.8),
              colors: [
                Colors.white.withValues(alpha: 0.22),
                Colors.white.withValues(alpha: 0),
                Colors.white.withValues(alpha: 0.10),
                Colors.black.withValues(alpha: 0.18),
              ],
              stops: const [0, 0.4, 0.62, 1],
            ).createShader(r),
        );
    case SkinFinish.wood:
      final random = math.Random(8);
      final plank = math.max(60.0, w / 4);
      for (var x = r.left; x < r.right; x += plank) {
        canvas.drawRect(
          Rect.fromLTWH(x, r.top, plank, h),
          Paint()
            ..color = (random.nextBool() ? Colors.black : Colors.white)
                .withValues(alpha: random.nextDouble() * 0.09),
        );
        final knot = Offset(
          x + plank * (0.3 + random.nextDouble() * 0.4),
          r.top + h * random.nextDouble(),
        );
        canvas
          ..save()
          ..clipRect(Rect.fromLTWH(x, r.top, plank, h));
        for (var g = 2.0; g < plank; g += 3 + random.nextDouble() * 5) {
          final p = Path()..moveTo(x + g, r.top);
          for (var y = r.top; y <= r.bottom + 14; y += 14) {
            final near = math.exp(-math.pow((y - knot.dy) / 34, 2));
            final side = x + g < knot.dx ? -1 : 1;
            p.lineTo(x + g + math.sin(y / 70 + x) * 3 + near * side * 9, y);
          }
          canvas.drawPath(
            p,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.7 + random.nextDouble() * 1.4
              ..color = Colors.black.withValues(
                alpha: 0.10 + random.nextDouble() * 0.16,
              ),
          );
        }
        canvas
          ..drawOval(
            Rect.fromCenter(center: knot, width: 9, height: 20),
            Paint()..color = Colors.black.withValues(alpha: 0.26),
          )
          ..restore()
          ..drawRect(
            Rect.fromLTWH(x, r.top, 1.4, h),
            Paint()..color = Colors.black.withValues(alpha: 0.38),
          );
      }
    case SkinFinish.hologram:
      const bands = [
        Color(0x80FF8AD8),
        Color(0x80FFE98A),
        Color(0x808AFFC8),
        Color(0x808AD4FF),
        Color(0x80C69AFF),
      ];
      canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-1, -0.6),
            end: const Alignment(-0.2, 0.1),
            tileMode: TileMode.mirror,
            colors: bands,
          ).createShader(r),
      );
      final facets = math.Random(6);
      final size = math.max(34.0, w / 8);
      for (var y = r.top; y < r.bottom; y += size) {
        for (var x = r.left; x < r.right; x += size) {
          for (final up in const [true, false]) {
            canvas.drawPath(
              Path()
                ..moveTo(x, y + size)
                ..lineTo(x + size, y)
                ..lineTo(up ? x : x + size, up ? y : y + size)
                ..close(),
              Paint()
                ..color = (facets.nextInt(3) == 0 ? Colors.black : Colors.white)
                    .withValues(alpha: facets.nextDouble() * 0.17),
            );
          }
        }
      }
  }
  canvas.restore();
}
