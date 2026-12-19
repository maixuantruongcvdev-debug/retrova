import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// The outline of the round buttons. The order is part of shared links: add
/// new ones at the end.
enum ButtonShape {
  round('Round'),
  square('Square'),
  hexagon('Hexagon'),
  octagon('Octagon'),
  diamond('Diamond'),
  flower('Flower'),
  star('Star'),
  heart('Heart');

  const ButtonShape(this.label);
  final String label;

  /// Letters have less room in some shapes.
  double get letter => switch (this) {
    star || heart => 0.5,
    diamond => 0.54,
    _ => 0.62,
  };

  Path path(Offset c, double r) {
    Path polygon(int n, double radius, double turn) {
      final points = [
        for (var i = 0; i < n; i++)
          c +
              Offset(
                    math.cos(turn + i * 2 * math.pi / n),
                    math.sin(turn + i * 2 * math.pi / n),
                  ) *
                  radius,
      ];
      return _rounded(points, r * 0.26);
    }

    switch (this) {
      case round:
        return Path()..addOval(Rect.fromCircle(center: c, radius: r));
      case square:
        return Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCircle(center: c, radius: r * 0.9),
            Radius.circular(r * 0.36),
          ),
        );
      case hexagon:
        return polygon(6, r * 1.06, 0);
      case octagon:
        return polygon(8, r * 1.05, math.pi / 8);
      case diamond:
        return polygon(4, r * 1.14, 0);
      case flower:
        var p = Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.62));
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3 - math.pi / 2;
          p = Path.combine(
            PathOperation.union,
            p,
            Path()..addOval(
              Rect.fromCircle(
                center: c + Offset(math.cos(a), math.sin(a)) * r * 0.62,
                radius: r * 0.42,
              ),
            ),
          );
        }
        return p;
      case star:
        return _rounded([
          for (var i = 0; i < 10; i++)
            c +
                Offset(
                      math.cos(i * math.pi / 5 - math.pi / 2),
                      math.sin(i * math.pi / 5 - math.pi / 2),
                    ) *
                    (i.isEven ? r * 1.18 : r * 0.7) +
                Offset(0, r * 0.06),
        ], r * 0.16);
      case heart:
        final s = r * 1.08, y = c.dy + r * 0.06;
        return Path()
          ..moveTo(c.dx, y + s * 0.92)
          ..cubicTo(
            c.dx - s * 0.55,
            y + s * 0.5,
            c.dx - s * 1.12,
            y + s * 0.12,
            c.dx - s * 1.02,
            y - s * 0.38,
          )
          ..cubicTo(
            c.dx - s * 0.92,
            y - s * 0.96,
            c.dx - s * 0.22,
            y - s * 1.02,
            c.dx,
            y - s * 0.46,
          )
          ..cubicTo(
            c.dx + s * 0.22,
            y - s * 1.02,
            c.dx + s * 0.92,
            y - s * 0.96,
            c.dx + s * 1.02,
            y - s * 0.38,
          )
          ..cubicTo(
            c.dx + s * 1.12,
            y + s * 0.12,
            c.dx + s * 0.55,
            y + s * 0.5,
            c.dx,
            y + s * 0.92,
          )
          ..close();
    }
  }
}

/// A polygon with soft corners.
Path _rounded(List<Offset> p, double radius) {
  final path = Path();
  for (var i = 0; i < p.length; i++) {
    final a = p[(i - 1) % p.length], b = p[i], c = p[(i + 1) % p.length];
    final ba = a - b, bc = c - b;
    final cut = math.min(radius, math.min(ba.distance, bc.distance) * 0.45);
    final from = b + ba / ba.distance * cut, to = b + bc / bc.distance * cut;
    i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
    path.quadraticBezierTo(b.dx, b.dy, to.dx, to.dy);
  }
  return path..close();
}

/// The order is part of shared links: add new ones at the end.
enum DpadShape {
  cross('Classic'),
  soft('Soft'),
  disc('Disc'),
  keys('Four Keys'),
  petals('Petals');

  const DpadShape(this.label);
  final String label;

  bool get joined => this != keys && this != petals;

  /// Around [c], [arm] wide and [reach] long.
  Path path(Offset c, double arm, double reach) {
    Path bar(double w, double h, double radius) => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: w, height: h),
          Radius.circular(radius),
        ),
      );
    switch (this) {
      case cross || soft:
        final radius = this == soft ? arm * 0.5 : arm * 0.14;
        return Path.combine(
          PathOperation.union,
          bar(arm, reach * 2, radius),
          bar(reach * 2, arm, radius),
        );
      case disc:
        return Path()..addOval(Rect.fromCircle(center: c, radius: reach));
      case keys || petals:
        final p = Path();
        for (var i = 0; i < 4; i++) {
          final a = i * math.pi / 2;
          final out = Offset(math.cos(a), math.sin(a));
          final side = Offset(-out.dy, out.dx);
          if (this == petals) {
            p.addOval(
              Rect.fromCircle(
                center: c + out * reach * 0.62,
                radius: arm * 0.5,
              ),
            );
            continue;
          }
          final near = reach * 0.14, half = arm * 0.5;
          p.addPath(
            _rounded([
              c + out * near,
              c + out * (near + half) + side * half,
              c + out * reach + side * half,
              c + out * reach - side * half,
              c + out * (near + half) - side * half,
            ], arm * 0.16),
            Offset.zero,
          );
        }
        return p;
    }
  }
}

/// What a sticker shows. The order is part of shared links: add new ones at
/// the end.
enum StickerKind {
  text('Text', 0xFFFFFFFF),
  heart('Heart', 0xFFFF4D7D),
  star('Star', 0xFFFFC72E),
  bolt('Bolt', 0xFFFFD83D),
  flame('Flame', 0xFFFF5A2B),
  planet('Planet', 0xFF9B6BFF),
  rocket('Rocket', 0xFFE5343D),
  ghost('Ghost', 0xFFF4F1FF),
  crown('Crown', 0xFFFFC02E),
  skull('Skull', 0xFFF2EEE2),
  cat('Cat', 0xFFFF9D42),
  gem('Gem', 0xFF35D6FF),
  moon('Moon', 0xFFFFE28A),
  sun('Sun', 0xFFFFB020),
  cloud('Cloud', 0xFFFFFFFF),
  flower('Flower', 0xFFFF8FC0),
  cherry('Cherries', 0xFFE0263C),
  note('Music', 0xFF2F6BFF),
  smile('Smile', 0xFFFFD83D),
  paw('Paw', 0xFF6E4327),
  sword('Sword', 0xFFB9C6D6),
  shield('Shield', 0xFF2F6BFF),
  potion('Potion', 0xFF8CE04A),
  butterfly('Butterfly', 0xFF6FB7FF),
  gamepad('Gamepad', 0xFF8C93A3),
  circle('Circle', 0xFFFF6FB0),
  ring('Ring', 0xFF35D6FF),
  square('Square', 0xFF32B35A),
  triangle('Triangle', 0xFFFF7A1F),
  stripe('Stripe', 0xFFFFFFFF),
  spark('Spark', 0xFFFFF1B8);

  const StickerKind(this.label, this.tint);
  final String label;
  final int tint;

  bool get plain => switch (this) {
    circle || ring || square || triangle || stripe || spark => true,
    _ => false,
  };
}

/// The order is part of shared links: at most 32, add new ones at the end.
enum StickerFont {
  bold('Bold', null, FontWeight.w900),
  marker('Marker', 'Marker Felt', FontWeight.w700),
  chalk('Chalk', 'Chalkboard SE', FontWeight.w700),
  script('Script', 'Snell Roundhand', FontWeight.w900),
  slab('Slab', 'American Typewriter', FontWeight.w700),
  wide('Wide', 'Copperplate', FontWeight.w700),
  mono('Mono', 'Menlo', FontWeight.w700);

  const StickerFont(this.label, this.family, this.weight);
  final String label;
  final String? family;
  final FontWeight weight;
}

/// Something stuck on the body. [u] runs across it from 0 to 1. [v] runs from
/// 0 at the top edge to 1 where the controls begin and 2 at the bottom edge,
/// so a sticker keeps its place on every screen.
class SkinSticker {
  const SkinSticker(
    this.kind, {
    this.u = 0.5,
    this.v = 1.5,
    this.size = 0.16,
    this.angle = 0,
    required this.color,
    this.flip = false,
    this.outline = true,
    this.text = '',
    this.font = StickerFont.bold,
  });

  final StickerKind kind;
  final double u, v;

  /// As a share of the width of the console.
  final double size;
  final double angle;
  final Color color;
  final bool flip;

  /// The white edge of a sticker that was cut out.
  final bool outline;
  final String text;
  final StickerFont font;

  static const minSize = 0.05, maxSize = 0.9;

  SkinSticker copy({
    double? u,
    double? v,
    double? size,
    double? angle,
    Color? color,
    bool? flip,
    bool? outline,
    String? text,
    StickerFont? font,
  }) => SkinSticker(
    kind,
    u: u ?? this.u,
    v: v ?? this.v,
    size: size ?? this.size,
    angle: angle ?? this.angle,
    color: color ?? this.color,
    flip: flip ?? this.flip,
    outline: outline ?? this.outline,
    text: text ?? this.text,
    font: font ?? this.font,
  );

  TextPainter _lettering(double unit, {Paint? paint}) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: size * unit * 0.5,
        fontFamily: font.family,
        fontWeight: font.weight,
        height: 1.1,
        color: paint == null ? color : null,
        foreground: paint,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  /// Without the turn, on a console [unit] wide.
  Size extent(double unit) {
    final s = size * unit;
    if (kind == StickerKind.text) {
      final t = _lettering(unit);
      final box = t.size;
      t.dispose();
      return box;
    }
    if (kind == StickerKind.stripe) return Size(s, s * 0.16);
    final sprite = _sprites[kind];
    if (sprite == null) return Size(s, s);
    final most = math.max(sprite.columns, sprite.rows);
    return Size(s * sprite.columns / most, s * sprite.rows / most);
  }

  /// At the origin of [canvas].
  void paint(Canvas canvas, double unit) {
    canvas.save();
    canvas.rotate(angle);
    if (flip) canvas.scale(-1, 1);
    final s = size * unit;
    final sprite = _sprites[kind];
    if (sprite != null) {
      final cell = s / math.max(sprite.columns, sprite.rows);
      canvas
        ..scale(cell)
        ..translate(-sprite.columns / 2, -sprite.rows / 2);
      sprite.paint(canvas, color, outline: outline);
    } else if (kind == StickerKind.text) {
      final edge = math.max(2.0, s * 0.07);
      if (outline) {
        for (final (c, dy) in [
          (const Color(0x40000000), edge * 0.5),
          (_edgeFor(color), 0.0),
        ]) {
          final back = _lettering(
            unit,
            paint: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = edge
              ..strokeJoin = StrokeJoin.round
              ..color = c,
          );
          back.paint(canvas, Offset(-back.width / 2, -back.height / 2 + dy));
          back.dispose();
        }
      }
      final front = _lettering(unit);
      front.paint(canvas, Offset(-front.width / 2, -front.height / 2));
      front.dispose();
    } else {
      final shape = _outlineOf(kind, s);
      if (outline) {
        final edge = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(3, s * 0.09)
          ..strokeJoin = StrokeJoin.round;
        canvas
          ..drawPath(
            shape.shift(Offset(0, s * 0.025)),
            edge..color = const Color(0x40000000),
          )
          ..drawPath(shape, edge..color = _edgeFor(color));
      }
      canvas.drawPath(shape, Paint()..color = color);
    }
    canvas.restore();
  }

  /// White, unless the sticker itself is nearly white.
  static Color _edgeFor(Color c) => c.computeLuminance() > 0.82
      ? const Color(0xFF22222A)
      : const Color(0xFFFFFFFF);
}

Path _outlineOf(StickerKind kind, double s) {
  final r = s / 2;
  final box = Rect.fromCircle(center: Offset.zero, radius: r);
  return switch (kind) {
    StickerKind.circle => Path()..addOval(box),
    StickerKind.ring =>
      Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(box)
        ..addOval(box.deflate(r * 0.42)),
    StickerKind.square =>
      Path()..addRRect(
        RRect.fromRectAndRadius(
          box.deflate(r * 0.08),
          Radius.circular(r * 0.2),
        ),
      ),
    StickerKind.triangle => _rounded([
      Offset(0, -r * 0.95),
      Offset(r, r * 0.8),
      Offset(-r, r * 0.8),
    ], r * 0.2),
    StickerKind.stripe =>
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.16),
          Radius.circular(s * 0.08),
        ),
      ),
    _ =>
      Path()
        ..moveTo(0, -r)
        ..quadraticBezierTo(r * 0.14, -r * 0.14, r, 0)
        ..quadraticBezierTo(r * 0.14, r * 0.14, 0, r)
        ..quadraticBezierTo(-r * 0.14, r * 0.14, -r, 0)
        ..quadraticBezierTo(-r * 0.14, -r * 0.14, 0, -r)
        ..close(),
  };
}

/// A picture made of squares. X is the colour of the sticker, o lighter and
/// x darker; the other letters have colours of their own.
class _Sprite {
  _Sprite(List<String> rows, {bool mirror = false, bool quad = false})
    : _grid = _grow(rows, mirror: mirror || quad, quad: quad);

  final List<String> _grid;
  int get columns => _grid.first.length;
  int get rows => _grid.length;

  static List<String> _grow(
    List<String> rows, {
    required bool mirror,
    required bool quad,
  }) {
    if (!mirror) return rows;
    String other(String s) => s.split('').reversed.join().replaceAll('o', 'X');
    final wide = [for (final r in rows) r + other(r)];
    return quad
        ? [...wide, for (final r in wide.reversed) r.replaceAll('o', 'X')]
        : wide;
  }

  static const _fixed = {
    'W': Color(0xFFFFFFFF),
    'K': Color(0xFF23202E),
    'Y': Color(0xFFFFD84A),
    'O': Color(0xFFFF8A2A),
    'R': Color(0xFFE5343D),
    'G': Color(0xFF3FA65A),
    'B': Color(0xFF7A4A28),
    'P': Color(0xFFFF9DB5),
    'C': Color(0xFFD8F2FA),
  };

  static Path _path(int rows, int columns, bool Function(int x, int y) on) {
    const over = 0.04;
    final p = Path();
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < columns; x++) {
        if (!on(x, y)) continue;
        final from = x;
        while (x + 1 < columns && on(x + 1, y)) {
          x++;
        }
        p.addRect(
          Rect.fromLTRB(from + 0.0, y + 0.0, x + 1 + over, y + 1 + over),
        );
      }
    }
    return p;
  }

  late final Map<String, Path> _paths = {
    for (final k in {for (final r in _grid) ...r.split('')}..remove('.'))
      k: _path(rows, columns, (x, y) => _grid[y][x] == k),
  };

  late final Path _edge = () {
    bool at(int x, int y) =>
        x >= 0 && y >= 0 && x < columns && y < rows && _grid[y][x] != '.';
    return _path(rows + 2, columns + 2, (x, y) {
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (at(x - 1 + dx, y - 1 + dy)) return true;
        }
      }
      return false;
    }).shift(const Offset(-1, -1));
  }();

  void paint(Canvas canvas, Color tint, {required bool outline}) {
    if (outline) {
      canvas
        ..drawPath(
          _edge.shift(const Offset(0, 0.7)),
          Paint()..color = const Color(0x40000000),
        )
        ..drawPath(_edge, Paint()..color = SkinSticker._edgeFor(tint));
    }
    _paths.forEach((k, p) {
      canvas.drawPath(
        p,
        Paint()
          ..color = switch (k) {
            'X' => tint,
            'o' => Color.lerp(tint, const Color(0xFFFFFFFF), 0.5)!,
            'x' => Color.lerp(tint, const Color(0xFF000000), 0.28)!,
            _ => _fixed[k]!,
          },
      );
    });
  }
}

final _sprites = <StickerKind, _Sprite>{
  StickerKind.heart: _Sprite([
    '..XXX..',
    '.XXXXX.',
    'XooXXXX',
    'XooXXXX',
    'XXXXXXX',
    'XXXXXXX',
    '.XXXXXX',
    '..XXXXX',
    '...XXXX',
    '....xXX',
    '.....xx',
    '......x',
  ], mirror: true),
  StickerKind.star: _Sprite([
    '.......X',
    '......XX',
    '......XX',
    '.....XoX',
    'XXXXXXoX',
    '.XXooooX',
    '..XXooXX',
    '...XXXXX',
    '...XXXXX',
    '..XXXXXX',
    '..XXXXxx',
    '.XXXxx..',
    '.XXx....',
  ], mirror: true),
  StickerKind.bolt: _Sprite([
    '....XXXXX.',
    '...XoXXX..',
    '...XoXX...',
    '..XoXX....',
    '..XXXXXXX.',
    '.XXXXXXx..',
    '....XXx...',
    '...XXx....',
    '...Xx.....',
    '..Xx......',
    '..x.......',
  ]),
  StickerKind.flame: _Sprite([
    '.....X.....',
    '....XX.....',
    '...XXX.X...',
    '...XXXXX...',
    '..XXoXXXX..',
    '.XXoooXXX..',
    '.XXoYooXXX.',
    'XXooYYooXX.',
    'XXoYYYYoXX.',
    'XXoYWWYoXX.',
    '.XXoYYoXX..',
    '..xxxxxx...',
  ]),
  StickerKind.planet: _Sprite([
    '......XXXX......',
    '....XXXXXXXX....',
    '...XooXXXXXXX.YY',
    '..XooXXXXXXXYYY.',
    '..XoXXXXXXYYYx..',
    '..XXXXXXYYYXxx..',
    '..XXXYYYYXXXxx..',
    '.YYYYYXXXXXxx...',
    'YYYYXXXXXXxx....',
    'YY..XXXxxxx.....',
    '......xxx.......',
  ]),
  StickerKind.rocket: _Sprite([
    '.....X',
    '....XX',
    '...XXX',
    '...WWW',
    '..WWWW',
    '..WWKK',
    '..WWKC',
    '..WWWW',
    '.XWWWW',
    'XXWWWW',
    'XX.WWW',
    'X...YY',
    '....OY',
    '.....O',
  ], mirror: true),
  StickerKind.ghost: _Sprite([
    '...XXX',
    '..XXXX',
    '.XXXXX',
    '.XXKXX',
    '.XXKXX',
    'XXXXXX',
    'XXPXXK',
    '.XXXXX',
    '.XXXXX',
    '.XXXXX',
    '.xX.xX',
    '.x...x',
  ], mirror: true),
  StickerKind.crown: _Sprite([
    'X.....X',
    'X.....X',
    'XX...XX',
    'XXX.XXX',
    'XoXXXXX',
    'XooXXXX',
    'XXXXXXX',
    'XXCXXXR',
    'XXXXXXX',
    'xxxxxxx',
  ], mirror: true),
  StickerKind.skull: _Sprite([
    '..XXXX',
    '.XXXXX',
    'XoXXXX',
    'XoXXXX',
    'XXKKXX',
    'XKKKXX',
    'XKKKXX',
    'xXKXXK',
    '.xXXXK',
    '..XXXX',
    '..XKXK',
    '..XKXK',
    '...xxx',
  ], mirror: true),
  StickerKind.cat: _Sprite([
    'X......',
    'XX.....',
    'XPX....',
    'XPXXXXX',
    'XXXXXXX',
    'XXXXXXX',
    'XXKKXXX',
    'XXKKXXX',
    'XXXXXXP',
    'XWXXXKW',
    '.XWWWWK',
    '..XXWWW',
  ], mirror: true),
  StickerKind.gem: _Sprite([
    '...XXXX',
    '..XooXX',
    '.XooXXX',
    'XoooXXX',
    'xxxxxxx',
    '.XooXXX',
    '..XoXXX',
    '...XXXX',
    '....XXx',
    '.....Xx',
    '......x',
  ], mirror: true),
  StickerKind.moon: _Sprite([
    '....XXXX...',
    '..XXXXX....',
    '.XoXXX.....',
    '.XoXX......',
    'XoXXX......',
    'XoXXX......',
    'XXXXX......',
    '.XXXXX....X',
    '.XXXXXXXXXX',
    '..XXXXXXXx.',
    '....xxxx...',
  ]),
  StickerKind.sun: _Sprite([
    '.......X',
    '.......X',
    '..X.....',
    '...X.XXX',
    '....XXXX',
    '...XXooX',
    '...XooXX',
    'XX.XoXXX',
  ], quad: true),
  StickerKind.cloud: _Sprite([
    '......XXXX......',
    '.....XXXXXX.....',
    '..XXXXXXXXXXX...',
    '.XXXXXXXXXXXXXX.',
    'XXXXXXXXXXXXXXXX',
    'XXXXXXXXXXXXXXXX',
    'xXXXXXXxXXXXXXXx',
    '.xxxxxx.xxxxxxx.',
  ]),
  StickerKind.flower: _Sprite([
    '.....XX',
    '....XXX',
    '....XoX',
    '....XXX',
    '.XXXXYY',
    'XXoXYYY',
    'XXXXYYY',
  ], quad: true),
  StickerKind.cherry: _Sprite([
    '.........GG..',
    '.......GGG...',
    '......G.G....',
    '.....G..G....',
    '....G...G....',
    '...G....GG...',
    '.XXXX...XXXX.',
    'XooXXX.XooXXX',
    'XoXXXX.XoXXXX',
    'XXXXXx.XXXXXx',
    'XXXXxx.XXXXxx',
    '.Xxxx...Xxxx.',
  ]),
  StickerKind.note: _Sprite([
    '...XXXXXXX',
    '...XXXXXXX',
    '...X.....X',
    '...X.....X',
    '...X.....X',
    '...X.....X',
    '.XXX...XXX',
    'XoXX..XoXX',
    'XXXx..XXXx',
    '.xx....xx.',
  ]),
  StickerKind.smile: _Sprite([
    '....XXX',
    '..XXXXX',
    '.XooXXX',
    '.XoXXXX',
    'XXXKXXX',
    'XXXKXXX',
    'XXXKXXX',
    'XXXXXXX',
    'XXKXXXX',
    'XXXKXXX',
    '.XXXKKK',
    '.XXXXXX',
    '..xxXXX',
    '....xxx',
  ], mirror: true),
  StickerKind.paw: _Sprite([
    '...XX..',
    '..XXXX.',
    '..XXXX.',
    'XX.XX..',
    'XXX....',
    'XXX..XX',
    '.X..XXX',
    '...XXXX',
    '..XXXXX',
    '..XXXXX',
    '..XXXXX',
    '...XXX.',
  ], mirror: true),
  StickerKind.sword: _Sprite([
    '..........XXX',
    '.........XoXX',
    '........XoXx.',
    '.......XoXx..',
    '......XoXx...',
    '.....XoXx....',
    'Y...XoXx.....',
    'YY.XoXx......',
    '.YYoXx.......',
    '..YYx........',
    '.BBYY........',
    'BBB.YY.......',
    'BB...........',
  ]),
  StickerKind.shield: _Sprite([
    'WWWWWW',
    'WXXXXW',
    'WXoXXW',
    'WXoXXW',
    'WWWWWW',
    'WxXXXW',
    'WxXXXW',
    '.WxXXW',
    '..WXXW',
    '...WXW',
    '....WW',
  ], mirror: true),
  StickerKind.potion: _Sprite([
    '...BBB',
    '...BBB',
    '..KKKK',
    '...KCC',
    '...KCC',
    '..KCCC',
    '.KXXXX',
    'KXoXXX',
    'KXoXXX',
    'KXXXXX',
    '.Kxxxx',
    '..KKKK',
  ], mirror: true),
  StickerKind.butterfly: _Sprite([
    '.....K.',
    'XXX...K',
    'XooXX.K',
    'XoooXXK',
    'XooWXXK',
    '.XXXXXK',
    '..XXXXK',
    '.XYXXXK',
    '.XYYXXK',
    '.XXXX.K',
    '..xx...',
  ], mirror: true),
  StickerKind.gamepad: _Sprite([
    '...XXX....XXX...',
    '.XXXXXXXXXXXXXX.',
    'XooKXXXXXXXXRXXX',
    'XoKKKXXXXXYXXCXX',
    'XXXKXXXXXXXXGXXX',
    'XXXXXXXXXXXXXXXX',
    'XXXXXXXXXXXXXXXX',
    'XXXXX......XXXXX',
    'XXXx........xXXX',
    '.xx..........xx.',
  ]),
};

/// Squares painted on the body by hand.
class SkinArt {
  const SkinArt(this.cells, this.palette);

  static const columns = 30;

  /// Rows above the controls, and beside them.
  static const top = 26, pad = 23, rows = top + pad;
  static const maxColors = 15;

  static SkinArt get empty => SkinArt(Uint8List(columns * rows), const []);

  /// 0 is nothing, 1 the first colour of the [palette].
  final Uint8List cells;
  final List<Color> palette;

  bool get isEmpty => cells.every((c) => c == 0);

  Color? at(int x, int y) {
    final c = cells[y * columns + x];
    return c == 0 ? null : palette[c - 1];
  }

  static double vOf(int row) => row <= top ? row / top : 1 + (row - top) / pad;
  static int rowAt(double v) => (v < 1 ? v * top : top + (v - 1) * pad).floor();

  /// With [color] on [at], or nothing there. Colours that are no longer used
  /// make room for new ones.
  SkinArt paint(Iterable<(int, int)> at, Color? color) {
    final next = Uint8List.fromList(cells);
    var colors = palette;
    var index = 0;
    if (color != null) {
      index = colors.indexWhere((c) => c.toARGB32() == color.toARGB32()) + 1;
      if (index == 0) {
        if (colors.length >= maxColors) {
          final used = {...next}..remove(0);
          final keep = used.toList()..sort();
          for (var i = 0; i < next.length; i++) {
            if (next[i] != 0) next[i] = keep.indexOf(next[i]) + 1;
          }
          colors = [for (final k in keep) colors[k - 1]];
        }
        if (colors.length < maxColors) {
          colors = [...colors, color];
          index = colors.length;
        } else {
          index = _nearest(colors, color) + 1;
        }
      }
    }
    for (final (x, y) in at) {
      if (x < 0 || y < 0 || x >= columns || y >= rows) continue;
      next[y * columns + x] = index;
    }
    return SkinArt(next, colors);
  }

  static int _nearest(List<Color> all, Color c) {
    double far(Color o) =>
        (o.r - c.r) * (o.r - c.r) +
        (o.g - c.g) * (o.g - c.g) +
        (o.b - c.b) * (o.b - c.b);
    var best = 0;
    for (var i = 1; i < all.length; i++) {
      if (far(all[i]) < far(all[best])) best = i;
    }
    return best;
  }

  /// Every cell that a bucket of paint at [x], [y] would reach.
  Set<(int, int)> area(int x, int y) {
    final from = cells[y * columns + x];
    final seen = <(int, int)>{(x, y)};
    final open = [(x, y)];
    while (open.isNotEmpty) {
      final (cx, cy) = open.removeLast();
      for (final n in [
        (cx + 1, cy),
        (cx - 1, cy),
        (cx, cy + 1),
        (cx, cy - 1),
      ]) {
        final (nx, ny) = n;
        if (nx < 0 || ny < 0 || nx >= columns || ny >= rows) continue;
        if (cells[ny * columns + nx] == from && seen.add(n)) open.add(n);
      }
    }
    return seen;
  }
}

/// Where things on the body are, on one screen.
class SkinMap {
  const SkinMap(this.size, {required this.padTop}) : left = null, right = null;

  /// Sideways the two halves of the body go to the left and right of the
  /// screen, [left] and [right] wide.
  const SkinMap.sideways(this.size, {required this.left, required this.right})
    : padTop = 0;

  final Size size;
  final double padTop;
  final double? left, right;

  /// How wide the console is.
  double get unit =>
      left == null ? size.width : math.min(left! + right!, size.height * 1.1);

  Offset at(double u, double v, {bool? inRight}) {
    final l = left, r = right;
    final h = size.height;
    if (l == null || r == null) {
      return Offset(
        u * size.width,
        v < 1 ? v * padTop : padTop + (v - 1) * (h - padTop),
      );
    }
    final pad = math.min(h * 0.74, unit * 0.78);
    return Offset(
      (inRight ?? u >= 0.5) ? size.width - (1 - u) * 2 * r : u * 2 * l,
      v < 1 ? v * (h - pad) : h - (2 - v) * pad,
    );
  }

  /// The other way round. Only upright.
  (double, double) of(Offset p) => (
    p.dx / size.width,
    p.dy < padTop
        ? p.dy / padTop
        : 1 + (p.dy - padTop) / (size.height - padTop),
  );

  void paintArt(Canvas canvas, SkinArt art) {
    const n = SkinArt.columns;
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < SkinArt.rows; y++) {
      final v0 = SkinArt.vOf(y), v1 = SkinArt.vOf(y + 1);
      for (var x = 0; x < n; x++) {
        final c = art.cells[y * n + x];
        if (c == 0) continue;
        final from = x, half = x >= n ~/ 2;
        while (x + 1 < n &&
            art.cells[y * n + x + 1] == c &&
            (x + 1 >= n ~/ 2) == half) {
          x++;
        }
        final a = at(from / n, v0, inRight: half);
        final b = at((x + 1) / n, v1, inRight: half);
        canvas.drawRect(
          Rect.fromLTRB(a.dx, a.dy, b.dx + 0.5, b.dy + 0.5),
          paint..color = art.palette[c - 1],
        );
      }
    }
  }

  void paintStickers(Canvas canvas, List<SkinSticker> stickers) {
    for (final s in stickers) {
      final p = at(s.u, s.v);
      canvas
        ..save()
        ..translate(p.dx, p.dy);
      s.paint(canvas, unit);
      canvas.restore();
    }
  }
}

/// Everything on a skin besides its colours, pattern and finish.
class SkinExtras {
  const SkinExtras({
    this.buttons = ButtonShape.round,
    this.dpad = DpadShape.cross,
    this.scale = 1,
    this.turn = 0,
    this.strength = 1,
    this.light,
    this.cabinet,
    this.stickers = const [],
    this.art,
  });

  final ButtonShape buttons;
  final DpadShape dpad;

  /// Of the pattern: its size, its turn in degrees and how strong it is.
  final double scale;
  final int turn;
  final double strength;

  /// Lamps around the buttons.
  final Color? light;

  /// The TV above a console without a screen of its own.
  final Color? cabinet;
  final List<SkinSticker> stickers;
  final SkinArt? art;

  static const maxStickers = 24, minScale = 0.5, maxScale = 2.5;

  SkinExtras copy({
    ButtonShape? buttons,
    DpadShape? dpad,
    double? scale,
    int? turn,
    double? strength,
    (Color?,)? light,
    (Color?,)? cabinet,
    List<SkinSticker>? stickers,
    (SkinArt?,)? art,
  }) => SkinExtras(
    buttons: buttons ?? this.buttons,
    dpad: dpad ?? this.dpad,
    scale: scale ?? this.scale,
    turn: turn ?? this.turn,
    strength: strength ?? this.strength,
    light: light == null ? this.light : light.$1,
    cabinet: cabinet == null ? this.cabinet : cabinet.$1,
    stickers: stickers ?? this.stickers,
    art: art == null ? this.art : art.$1,
  );
}
