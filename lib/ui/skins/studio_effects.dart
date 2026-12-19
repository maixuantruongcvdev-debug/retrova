import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../skins/retro_skins.dart';
import '../../skins/skin_decor.dart';

/// A little square that flies off when a skin changes.
class StudioSpark {
  const StudioSpark(this.from, this.fly, this.size, this.color, this.start);
  final Offset from, fly;
  final double size;
  final Color color;

  /// When it sets off, from 0 to 1.
  final double start;

  static List<Color> _colors(RetroSkin s) => [
    s.shell.withValues(alpha: 1),
    s.shell2,
    s.button,
    s.pill,
    ?s.extras.light,
    Colors.white,
  ];

  /// Along the edge of the wave that starts at [origin].
  static List<StudioSpark> ring(Offset origin, RetroSkin skin, int n) {
    final random = math.Random();
    final colors = _colors(skin);
    return [
      for (var i = 0; i < n; i++)
        () {
          final a = random.nextDouble() * 2 * math.pi;
          final t = random.nextDouble() * 0.6;
          final out = Offset(math.cos(a), math.sin(a));
          return StudioSpark(
            origin +
                out * StudioWavePainter.reach * Curves.easeInOut.transform(t),
            out * (40 + random.nextDouble() * 90),
            3 + random.nextInt(4) * 2,
            colors[random.nextInt(colors.length)],
            t,
          );
        }(),
    ];
  }

  static List<StudioSpark> burst(Offset center, RetroSkin skin, int n) {
    final random = math.Random();
    final colors = _colors(skin);
    return [
      for (var i = 0; i < n; i++)
        () {
          final a = random.nextDouble() * 2 * math.pi;
          final out = Offset(math.cos(a), math.sin(a) * 1.3);
          return StudioSpark(
            center + out * 90,
            out * (120 + random.nextDouble() * 240),
            4 + random.nextInt(4) * 2,
            colors[random.nextInt(colors.length)],
            0.3 + random.nextDouble() * 0.18,
          );
        }(),
    ];
  }
}

class StudioSparkPainter extends CustomPainter {
  StudioSparkPainter(this.time, this.sparks) : super(repaint: time);
  final Animation<double> time;
  final List<StudioSpark> sparks;

  @override
  void paint(Canvas canvas, Size size) {
    if (!time.isAnimating) return;
    final paint = Paint();
    for (final s in sparks) {
      final t = ((time.value - s.start) / 0.4).clamp(0.0, 1.0);
      if (t == 0 || t == 1) continue;
      final p =
          s.from +
          s.fly * Curves.easeOutCubic.transform(t) +
          Offset(0, 60 * t * t);
      final d = s.size * (1 - t * 0.6);
      canvas.drawRect(
        Rect.fromCenter(center: p, width: d, height: d),
        paint..color = s.color.withValues(alpha: (1 - t) * 0.95),
      );
    }
  }

  @override
  bool shouldRepaint(StudioSparkPainter old) => true;
}

/// The old look outside a growing circle with a bright edge.
class StudioWavePainter extends CustomPainter {
  StudioWavePainter(this.time, this.old, this.origin, this.screen, this.edge)
    : super(repaint: time);
  final Animation<double> time;
  final ui.Image? Function() old;
  final Offset origin;

  /// The game goes on here.
  final Rect screen;
  final Color edge;

  static const reach = 620.0;

  @override
  void paint(Canvas canvas, Size size) {
    final image = old();
    if (image == null || !time.isAnimating) return;
    final t = Curves.easeInOut.transform(time.value);
    final radius = t * reach;
    final circle = Rect.fromCircle(center: origin, radius: radius);
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addOval(circle),
      )
      ..clipRect(screen, clipOp: ui.ClipOp.difference)
      ..drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
    final fade = (1 - time.value * 0.7).clamp(0.0, 1.0);
    canvas
      ..drawOval(
        circle,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..color = Color.lerp(
            edge,
            Colors.white,
            0.25,
          )!.withValues(alpha: 0.55 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawOval(
        circle,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: 0.9 * fade),
      );
  }

  @override
  bool shouldRepaint(StudioWavePainter old) => true;
}

/// Light that slides over the console while it is tilted.
class StudioGlarePainter extends CustomPainter {
  StudioGlarePainter(this.tilt);
  final Offset tilt;

  @override
  void paint(Canvas canvas, Size size) {
    final strong = math.min(1.0, tilt.distance);
    if (strong < 0.02) return;
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(-tilt.dx * 1.1, -tilt.dy * 1.1),
          radius: 0.9,
          colors: [
            Colors.white.withValues(alpha: 0.20 * strong),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(StudioGlarePainter old) => old.tilt != tilt;
}

/// The back of the console, for the moment it turns around.
class StudioBackPainter extends CustomPainter {
  StudioBackPainter(this.skin);
  final RetroSkin skin;

  @override
  void paint(Canvas canvas, Size size) {
    RetroShellPainter.paintPlastic(canvas, Offset.zero & size, skin);
    final hatch = RRect.fromRectAndRadius(
      Rect.fromLTWH(60, size.height * 0.56, size.width - 120, 190),
      const Radius.circular(18),
    );
    canvas
      ..drawRRect(hatch, Paint()..color = Colors.black.withValues(alpha: 0.16))
      ..drawRRect(
        hatch,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.black.withValues(alpha: 0.18),
      );
    for (final x in [30.0, size.width - 30]) {
      for (final y in [34.0, size.height - 34]) {
        canvas
          ..drawCircle(
            Offset(x, y),
            9,
            Paint()..color = Colors.black.withValues(alpha: 0.32),
          )
          ..drawLine(
            Offset(x - 5, y - 4),
            Offset(x + 5, y + 4),
            Paint()
              ..strokeWidth = 2.4
              ..color = Colors.white.withValues(alpha: 0.35),
          );
      }
    }
    final ink = skin.shell.computeLuminance() > 0.4
        ? const Color(0xFF1C1C22)
        : Colors.white;
    void line(String text, double y, double size, FontWeight weight) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: size,
            fontWeight: weight,
            letterSpacing: -0.3,
            color: ink.withValues(alpha: weight == FontWeight.w800 ? 1 : 0.7),
          ),
        ),
        textAlign: TextAlign.center,
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 320);
      t
        ..paint(canvas, Offset(195 - t.width / 2, y))
        ..dispose();
    }

    line(skin.name, size.height * 0.26, 40, FontWeight.w800);
    line('Made in Skin Studio', size.height * 0.26 + 54, 17, FontWeight.w600);
  }

  @override
  bool shouldRepaint(StudioBackPainter old) => old.skin != skin;
}

/// Squares to paint in.
class StudioGridPainter extends CustomPainter {
  StudioGridPainter(this.map, this.screen, {required this.padOnly});
  final SkinMap map;
  final Rect screen;
  final bool padOnly;

  @override
  void paint(Canvas canvas, Size size) {
    final from = padOnly ? SkinArt.top : 0;
    final top = map.at(0, SkinArt.vOf(from)).dy;
    final lines = Path();
    for (var x = 1; x < SkinArt.columns; x++) {
      final at = x * size.width / SkinArt.columns;
      lines
        ..moveTo(at, top)
        ..lineTo(at, size.height);
    }
    for (var y = from; y < SkinArt.rows; y++) {
      final at = map.at(0, SkinArt.vOf(y)).dy;
      lines
        ..moveTo(0, at)
        ..lineTo(size.width, at);
    }
    final line = Paint()..style = PaintingStyle.stroke;
    canvas
      ..clipRect(screen, clipOp: ui.ClipOp.difference)
      ..drawPath(
        lines.shift(const Offset(0.5, 0.5)),
        line..color = Colors.black.withValues(alpha: 0.13),
      )
      ..drawPath(lines, line..color = Colors.white.withValues(alpha: 0.15));
  }

  @override
  bool shouldRepaint(StudioGridPainter old) => old.padOnly != padOnly;
}

/// The frame around the sticker that is being changed.
class StudioStickerPainter extends CustomPainter {
  StudioStickerPainter({
    required this.map,
    required this.sticker,
    required this.handles,
    required this.guide,
  });
  final SkinMap map;
  final SkinSticker? sticker;
  final ({Offset delete, Offset turn})? handles;
  final bool guide;

  @override
  void paint(Canvas canvas, Size size) {
    final s = sticker, h = handles;
    if (s == null || h == null) return;
    if (guide) {
      canvas.drawLine(
        Offset(size.width / 2, 0),
        Offset(size.width / 2, size.height),
        Paint()
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFD84A),
      );
    }
    final c = map.at(s.u, s.v);
    final box = s.extent(map.unit);
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: box.width + 24,
        height: box.height + 24,
      ),
      const Radius.circular(8),
    );
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(s.angle);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = Colors.black.withValues(alpha: 0.35);
    canvas
      ..drawRRect(r, line)
      ..drawRRect(
        r,
        line
          ..strokeWidth = 2
          ..color = Colors.white,
      )
      ..restore();
    void knob(Offset at, Color color, void Function(Paint p) glyph) {
      canvas
        ..drawCircle(
          at.translate(0, 2),
          17,
          Paint()..color = Colors.black.withValues(alpha: 0.35),
        )
        ..drawCircle(at, 16, Paint()..color = color);
      glyph(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = color == Colors.white
              ? const Color(0xFF1C1C22)
              : Colors.white,
      );
    }

    knob(h.delete, const Color(0xFFE5343D), (p) {
      final a = h.delete;
      canvas
        ..drawLine(a.translate(-5, -5), a.translate(5, 5), p)
        ..drawLine(a.translate(5, -5), a.translate(-5, 5), p);
    });
    knob(h.turn, Colors.white, (p) {
      final a = h.turn;
      canvas
        ..drawArc(
          Rect.fromCircle(center: a, radius: 7),
          -math.pi * 0.35,
          math.pi * 1.5,
          false,
          p,
        )
        ..drawPath(
          Path()
            ..moveTo(a.dx - 1, a.dy - 9)
            ..lineTo(a.dx + 5, a.dy - 6)
            ..lineTo(a.dx + 1, a.dy - 1),
          p,
        );
    });
  }

  @override
  bool shouldRepaint(StudioStickerPainter old) => true;
}

/// Soft light in the colours of the skin, behind the console.
class StudioBackdrop extends StatelessWidget {
  const StudioBackdrop({super.key, required this.skin});
  final RetroSkin skin;

  static Color _deep(Color c) {
    final h = HSVColor.fromColor(c.withValues(alpha: 1));
    return h
        .withValue(math.min(h.value, 0.75))
        .withSaturation(math.min(1, h.saturation * 1.15))
        .toColor();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: _deep(skin.shell)),
      duration: const Duration(milliseconds: 900),
      builder: (context, a, _) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(
          end: _deep(
            skin.extras.light ??
                (skin.shell2 == skin.shell ? skin.button : skin.shell2),
          ),
        ),
        duration: const Duration(milliseconds: 900),
        builder: (context, b, _) => CustomPaint(
          painter: _BackdropPainter(a ?? Colors.black, b ?? Colors.black),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.a, this.b);
  final Color a, b;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    for (final (c, at, reach) in [
      (a, const Alignment(-0.8, -0.75), 1.0),
      (b, const Alignment(0.9, -0.1), 0.95),
    ]) {
      canvas.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
            center: at,
            radius: reach,
            colors: [c.withValues(alpha: 0.42), c.withValues(alpha: 0)],
          ).createShader(r),
      );
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.a != a || old.b != b;
}
