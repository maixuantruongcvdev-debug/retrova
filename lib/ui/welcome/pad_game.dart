import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

import '../../models/models.dart';
import 'pixel_art.dart';

class _Star {
  _Star(this.x, this.y, this.speed);
  double x, y;
  final double speed;
}

/// A tiny game for trying the controller: fly with the D-pad, fire with A or
/// B, catch or hit the stars.
class PadGame extends StatefulWidget {
  const PadGame({super.key, required this.pressed, required this.green});
  final ValueNotifier<Set<PadButton>> pressed;

  /// Four shades of green instead of colours.
  final bool green;

  static const night = Color(0xFF12103A);
  static const aspect = _PadGameState.columns / _PadGameState.rows;

  @override
  State<PadGame> createState() => _PadGameState();
}

class _PadGameState extends State<PadGame> with SingleTickerProviderStateMixin {
  static const columns = 40.0, rows = 36.0;

  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<int>(0);
  final _random = math.Random(7);
  Duration _last = Duration.zero;
  double _x = columns / 2, _y = rows - 7;
  double _cooldown = 0, _nextStar = 0.3, _time = 0;
  bool _touched = false;
  int _score = 0;
  final _stars = <_Star>[];
  final _shots = <Offset>[];
  final _sparks = <(Offset, Offset, double)>[];

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    _time += dt;
    final pad = widget.pressed.value;
    if (pad.isNotEmpty) _touched = true;
    if (_touched) {
      double axis(PadButton less, PadButton more) =>
          (pad.contains(more) ? 1.0 : 0) - (pad.contains(less) ? 1.0 : 0);
      _x += axis(PadButton.left, PadButton.right) * 30 * dt;
      _y += axis(PadButton.up, PadButton.down) * 24 * dt;
    } else {
      // Shows what to do until the player takes over.
      _x = columns / 2 + math.sin(_time * 1.3) * 12;
    }
    _x = _x.clamp(3, columns - 3);
    _y = _y.clamp(10, rows - 4);
    _cooldown -= dt;
    final fire =
        pad.contains(PadButton.a) ||
        pad.contains(PadButton.b) ||
        !_touched && _time % 1.1 < 0.04;
    if (fire && _cooldown <= 0) {
      _shots.add(Offset(_x, _y - 3));
      _cooldown = 0.2;
    }
    _nextStar -= dt;
    if (_nextStar <= 0) {
      _stars.add(
        _Star(
          4 + _random.nextDouble() * (columns - 8),
          -2,
          7 + _random.nextDouble() * 6,
        ),
      );
      _nextStar = 0.55 + _random.nextDouble() * 0.5;
    }
    for (var i = 0; i < _shots.length; i++) {
      _shots[i] = _shots[i].translate(0, -42 * dt);
    }
    _shots.removeWhere((s) => s.dy < -2);
    for (final star in _stars) {
      star.y += star.speed * dt;
    }
    _stars.removeWhere((star) {
      final caught = (star.x - _x).abs() < 4 && (star.y - _y).abs() < 4;
      final shot = _shots.indexWhere(
        (s) => (s.dx - star.x).abs() < 2.4 && (s.dy - star.y).abs() < 2.6,
      );
      if (shot >= 0) _shots.removeAt(shot);
      if (caught || shot >= 0) {
        _score++;
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          _sparks.add((
            Offset(star.x, star.y),
            Offset(math.cos(a), math.sin(a)) * 14,
            0.35,
          ));
        }
        return true;
      }
      return star.y > rows + 2;
    });
    for (var i = 0; i < _sparks.length; i++) {
      final (at, by, left) = _sparks[i];
      _sparks[i] = (at + by * dt, by, left - dt);
    }
    _sparks.removeWhere((s) => s.$3 <= 0);
    _frame.value++;
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _PadGamePainter(this, widget.green),
    ),
  );
}

class _PadGamePainter extends CustomPainter {
  _PadGamePainter(this.game, this.green) : super(repaint: game._frame);
  final _PadGameState game;
  final bool green;

  static const _ship = [
    '...#...',
    '..###..',
    '..#o#..',
    '.#####.',
    '#######',
    '#.+.+.#',
  ];
  static const _star = ['..#..', '.###.', '#####', '.###.', '.#.#.'];
  static const _numbers = [
    [7, 5, 5, 5, 7],
    [2, 6, 2, 2, 7],
    [7, 1, 7, 4, 7],
    [7, 1, 7, 1, 7],
    [5, 5, 7, 1, 1],
    [7, 4, 7, 1, 7],
    [7, 4, 7, 5, 7],
    [7, 1, 1, 1, 1],
    [7, 5, 7, 5, 7],
    [7, 5, 7, 1, 7],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _PadGameState.columns;
    Color c(int lcd, int color) => Color(green ? lcd : color);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = c(0xFF9BBC0F, 0xFF12103A),
    );
    final sheet = PixelSheet();
    void dot(double x, double y, Color color, [double w = 1]) => sheet.put(
      color,
      x.roundToDouble() * cell,
      y.roundToDouble() * cell,
      cell * w,
      cell,
    );
    for (var i = 0; i < 22; i++) {
      final speed = 2.0 + i % 3 * 3;
      dot(
        pixelNoise(i, 4) * 40,
        (pixelNoise(i, 5) * 36 + game._time * speed) % 36,
        c(0xFF8BAC0F, i.isEven ? 0xFF4A46A0 : 0xFF2C2870),
      );
    }
    void sprite(List<String> art, double x, double y, Map<String, Color> map) {
      for (final (dy, row) in art.indexed) {
        for (var dx = 0; dx < row.length; dx++) {
          final color = map[row[dx]];
          if (color != null) {
            dot(x - row.length / 2 + dx, y - art.length / 2 + dy, color);
          }
        }
      }
    }

    for (final s in game._shots) {
      dot(s.dx, s.dy, c(0xFF306230, 0xFF5CF2FF));
      dot(s.dx, s.dy + 1, c(0xFF306230, 0xFF2FA8D8));
    }
    for (final s in game._stars) {
      sprite(_star, s.x, s.y, {'#': c(0xFF306230, 0xFFFFC83D)});
    }
    for (final (at, _, left) in game._sparks) {
      dot(
        at.dx,
        at.dy,
        left > 0.15 ? c(0xFF0F380F, 0xFFFFF4D0) : c(0xFF306230, 0xFFE2571E),
      );
    }
    final flame = (game._time * 12).floor().isEven;
    sprite(_ship, game._x, game._y, {
      '#': c(0xFF0F380F, 0xFFF4F4FF),
      'o': c(0xFF8BAC0F, 0xFF9B6BFF),
      if (flame) '+': c(0xFF306230, 0xFFFF7A3D),
    });
    final score = '${game._score % 1000}';
    for (var i = 0; i < score.length; i++) {
      final glyph = _numbers[int.parse(score[i])];
      for (var y = 0; y < 5; y++) {
        for (var x = 0; x < 3; x++) {
          if (glyph[y] >> (2 - x) & 1 == 1) {
            dot(2.0 + i * 4 + x, 2.0 + y, c(0xFF0F380F, 0xFFFFFFFF));
          }
        }
      }
    }
    sheet.draw(canvas);
  }

  @override
  bool shouldRepaint(_PadGamePainter old) => old.green != green;
}
