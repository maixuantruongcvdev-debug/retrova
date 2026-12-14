import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';

/// Collects the pixels of a picture and draws them in one go.
class PixelSheet {
  final _corners = <double>[];
  final _colors = <int>[];

  void put(Color color, double x, double y, double w, double h) {
    final r = x + w, b = y + h, c = color.toARGB32();
    _corners.addAll([x, y, r, y, x, b, x, b, r, y, r, b]);
    _colors.addAll([c, c, c, c, c, c]);
  }

  void draw(Canvas canvas) {
    if (_colors.isEmpty) return;
    final pixels = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.fromList(_corners),
      colors: Int32List.fromList(_colors),
    );
    canvas.drawVertices(pixels, BlendMode.dst, Paint());
    pixels.dispose();
  }
}

const _bayer = [
  0, 8, 2, 10, //
  12, 4, 14, 6,
  3, 11, 1, 9,
  15, 7, 13, 5,
];

/// A steady value from 0 to 1 for a pixel.
double pixelNoise(int x, int y) {
  final n = math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return n - n.floorToDouble();
}

/// The app's planet, drawn in pixels: it turns, and its moon runs round the
/// ring. [turn] is in full turns, [reveal] brings the pixels in from 0 to 1.
class PixelPlanetPainter extends CustomPainter {
  PixelPlanetPainter({required double turn, this.reveal = 1})
    : turn = (turn * _steps).floorToDouble() / _steps;

  /// The picture moves in steps, like an old console would move it.
  static const _steps = 120;
  static const _grid = 48;

  final double turn;
  final double reveal;

  static const _shades = [
    Color(0xFF1E0F52),
    Color(0xFF3A1FA0),
    Color(0xFF5B3BFF),
    Color(0xFF7C56FF),
    Color(0xFF9B6BFF),
    Color(0xFFC4A6FF),
    Color(0xFFEFE6FF),
  ];
  static const _ring = Color(0xFFFFFFFF);
  static const _ringDim = Color(0xFF8C7BC8);
  static const _moon = Color(0xFFFFC83D);
  static const _moonDim = Color(0xFFB9791C);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.shortestSide / _grid;
    canvas.translate(
      (size.width - cell * _grid) / 2,
      (size.height - cell * _grid) / 2,
    );
    final sheet = PixelSheet();
    const r = 13.5, tilt = -0.32, rx = 22.0, ry = 6.2;
    final cosT = math.cos(tilt), sinT = math.sin(tilt);
    final angle = turn * 2 * math.pi;
    final mu = math.cos(angle) * rx * 0.93, mv = math.sin(angle) * ry * 0.93;
    final mx = mu * cosT - mv * sinT, my = mu * sinT + mv * cosT;
    for (var gy = 0; gy < _grid; gy++) {
      for (var gx = 0; gx < _grid; gx++) {
        final x = gx + 0.5 - _grid / 2, y = gy + 0.5 - _grid / 2;
        if (reveal < 1) {
          final order = pixelNoise(gx, gy) * 0.7 + (x * x + y * y) / 1900;
          if (order > reveal * 1.2) continue;
        }
        final u = x * cosT + y * sinT, v = -x * sinT + y * cosT;
        final e = math.sqrt(u * u / (rx * rx) + v * v / (ry * ry));
        final front = v > 0;
        final inside = x * x + y * y < r * r;
        final onMoon = (x - mx) * (x - mx) + (y - my) * (y - my) < 5.2;
        Color? color;
        if (onMoon && (mv > 0 || !inside)) {
          color = x - mx + (y - my) > 1 ? _moonDim : _moon;
        } else if (e > 0.84 && e < 1.02 && (front || !inside)) {
          color = front ? _ring : _ringDim;
        } else if (inside && !(front && e >= 1.02 && e < 1.2)) {
          color = _surface(x / r, y / r, gx, gy);
        }
        if (color != null) sheet.put(color, gx * cell, gy * cell, cell, cell);
      }
    }
    sheet.draw(canvas);
  }

  Color _surface(double x, double y, int gx, int gy) {
    final z = math.sqrt(math.max(0, 1 - x * x - y * y));
    final lon = math.atan2(x, z) / (2 * math.pi) + turn;
    // Cloud bands that bend a little as the planet turns.
    final band = math.sin(
      (y * 2.6 + 0.22 * math.sin(lon * 4 * math.pi) + 0.4) * math.pi,
    );
    final spot =
        math.cos((lon - 0.2) * 2 * math.pi) > 0.86 && (y - 0.34).abs() < 0.13;
    final light = (-0.55 * x - 0.6 * y + 0.58 * z).clamp(-0.2, 1.0);
    final level =
        light * 5.2 +
        band * 0.65 +
        (spot ? 1.3 : 0) +
        0.6 +
        (_bayer[(gy % 4) * 4 + gx % 4] / 16 - 0.5) * 0.9;
    return _shades[level.round().clamp(0, _shades.length - 1)];
  }

  @override
  bool shouldRepaint(PixelPlanetPainter old) =>
      old.turn != turn || old.reveal != reveal;
}

/// Stars in three layers. [shift] slides them, the near ones the furthest.
class PixelStarsPainter extends CustomPainter {
  PixelStarsPainter({required double time, this.shift = 0, this.strength = 1})
    : time = (time * 8).floorToDouble() / 8;
  final double time;
  final double shift;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = PixelSheet();
    final count = (size.width * size.height / 5200).clamp(40, 260).toInt();
    for (var i = 0; i < count; i++) {
      final layer = i % 3;
      final px = layer == 2 ? 3.0 : 2.0;
      var x = pixelNoise(i, 1) * size.width - shift * (14 + layer * 22);
      x %= size.width;
      final y = pixelNoise(i, 2) * size.height;
      final blink = math.sin(time * (0.8 + pixelNoise(i, 3)) + i);
      final a = (0.16 + layer * 0.14 + blink * 0.12) * strength;
      if (a <= 0.02) continue;
      final tint = i % 7 == 0
          ? const Color(0xFFB896FF)
          : const Color(0xFFFFFFFF);
      sheet.put(
        tint.withValues(alpha: (a * 10).round() / 10),
        (x / px).floorToDouble() * px,
        (y / px).floorToDouble() * px,
        px,
        px,
      );
    }
    sheet.draw(canvas);
  }

  @override
  bool shouldRepaint(PixelStarsPainter old) =>
      old.time != time || old.shift != shift || old.strength != strength;
}

/// The name in block letters. [shown] counts letters, the last one dropping
/// into place.
class PixelNamePainter extends CustomPainter {
  const PixelNamePainter({this.shown = 7});
  final double shown;

  static const _word = 'RETROVA';
  static const columns = 7 * 6 - 1, rows = 8;
  static const _letters = {
    'R': ['####.', '#...#', '#...#', '####.', '#.#..', '#..#.', '#...#'],
    'E': ['#####', '#....', '#....', '####.', '#....', '#....', '#####'],
    'T': ['#####', '..#..', '..#..', '..#..', '..#..', '..#..', '..#..'],
    'O': ['.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    'V': ['#...#', '#...#', '#...#', '#...#', '#...#', '.#.#.', '..#..'],
    'A': ['.###.', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final cell = math.min(size.width / columns, size.height / rows);
    canvas.translate((size.width - cell * columns) / 2, 0);
    final shade = PixelSheet(), face = PixelSheet();
    for (var i = 0; i < _word.length; i++) {
      final t = (shown - i).clamp(0.0, 1.0);
      if (t == 0) continue;
      final drop = ((1 - Curves.easeOut.transform(t)) * -5).roundToDouble();
      for (final (y, row) in _letters[_word[i]]!.indexed) {
        for (var x = 0; x < row.length; x++) {
          if (row[x] != '#') continue;
          final left = (i * 6 + x) * cell, top = (y + drop) * cell;
          shade.put(const Color(0xFF5B3BFF), left, top + cell, cell, cell);
          face.put(
            Color.lerp(
              const Color(0xFFFFFFFF),
              const Color(0xFFC4A6FF),
              y / 6,
            )!,
            left,
            top,
            cell,
            cell,
          );
        }
      }
    }
    shade.draw(canvas);
    face.draw(canvas);
  }

  @override
  bool shouldRepaint(PixelNamePainter old) => old.shown != shown;
}
