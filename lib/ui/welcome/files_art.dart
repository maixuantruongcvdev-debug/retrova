import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../models/models.dart';
import '../library/game_tiles.dart';
import 'pixel_art.dart';

/// Game files drop onto the shelf and turn into covers, over and over.
class FilesArt extends StatefulWidget {
  const FilesArt({super.key});

  @override
  State<FilesArt> createState() => _FilesArtState();
}

class _FilesArtState extends State<FilesArt>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6400),
  );

  static const _systems = [
    GameSystem.gbc,
    GameSystem.nes,
    GameSystem.snes,
    GameSystem.gba,
    GameSystem.genesis,
    GameSystem.nds,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0.8;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 14.0;
      final tile = math.min(
        (math.min(box.maxWidth, 460) - gap * 2) / 3,
        (box.maxHeight * 0.86 - gap) / 2,
      );
      final left = (box.maxWidth - tile * 3 - gap * 2) / 2;
      final top = (box.maxHeight - tile * 2 - gap) / 2;
      return AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < 6; i++)
              Positioned(
                left: left + (i % 3) * (tile + gap),
                top: top + (i ~/ 3) * (tile + gap),
                width: tile,
                height: tile,
                child: _tile(i, tile, box.maxHeight),
              ),
          ],
        ),
      );
    },
  );

  Widget _tile(int i, double tile, double height) {
    double part(double from, double to) =>
        ((_c.value - from) / (to - from)).clamp(0.0, 1.0);
    final start = 0.02 + i * 0.055;
    final fall = Curves.easeOutBack.transform(part(start, start + 0.13));
    final turn = Curves.easeInOut.transform(part(start + 0.15, start + 0.24));
    final gone = part(0.93, 0.99);
    final falling = part(start, start + 0.05);
    final card = turn < 0.5
        ? _FileCard(system: _systems[i], tile: tile)
        : ClipRRect(
            borderRadius: BorderRadius.circular(tile * 0.16),
            child: CustomPaint(
              size: Size.square(tile),
              painter: i == 0
                  ? const FeaturedCoverPainter('signal')
                  : _ScenePainter(i - 1),
            ),
          );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x0DFFFFFF),
              borderRadius: BorderRadius.circular(tile * 0.16),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: falling * (1 - gone),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..translateByDouble(
                  (1 - fall) * (1 - i % 3) * tile * 0.5,
                  (fall - 1) * height * 0.5,
                  0,
                  1,
                )
                ..rotateZ((1 - fall) * (i.isEven ? 0.5 : -0.5))
                ..rotateY(turn < 0.5 ? turn * math.pi : (turn - 1) * math.pi),
              child: Center(child: card),
            ),
          ),
        ),
      ],
    );
  }
}

class _FileCard extends StatelessWidget {
  const _FileCard({required this.system, required this.tile});
  final GameSystem system;
  final double tile;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tile * 0.66,
    height: tile * 0.84,
    child: CustomPaint(
      painter: const _PagePainter(),
      child: Align(
        alignment: const Alignment(0, 0.62),
        child: Text(
          '.${system.extensions.first}',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: tile * 0.17,
            fontWeight: FontWeight.w800,
            color: Color.lerp(system.tint, CupertinoColors.black, 0.25),
          ),
        ),
      ),
    ),
  );
}

class _PagePainter extends CustomPainter {
  const _PagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final px = size.width / 12;
    final ear = px * 4;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width - ear, 0)
        ..lineTo(size.width, ear)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = const Color(0xFFF2EFFF),
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width - ear, 0)
        ..lineTo(size.width - ear, ear)
        ..lineTo(size.width, ear)
        ..close(),
      Paint()..color = const Color(0xFFB9ABE8),
    );
    final sheet = PixelSheet();
    const pad = ['.######.', '#.####o#', '...##o##', '#.######', '##....##'];
    for (final (y, row) in pad.indexed) {
      for (var x = 0; x < row.length; x++) {
        if (row[x] == '#') {
          sheet.put(
            const Color(0xFF5B3BFF),
            px * (2 + x),
            px * (4.5 + y),
            px,
            px,
          );
        }
      }
    }
    sheet.draw(canvas);
  }

  @override
  bool shouldRepaint(_PagePainter old) => false;
}

/// Small made-up title screens.
class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene);
  final int scene;
  static const _n = 24;

  static bool _disc(int x, int y, double cx, double cy, double r) =>
      (x - cx) * (x - cx) + (y - cy) * (y - cy) < r * r;

  static int _sunset(int x, int y) {
    final hill = 15 - 4 * math.sin(x * 0.42 + 0.6) - 1.5 * math.sin(x * 1.1);
    if (y >= 19) {
      return (x + y * 3) % 7 < 2 && y.isOdd ? 0xFFFFB35C : 0xFF3A1D6E;
    }
    if (y > hill) return y > hill + 2.2 ? 0xFF2A1454 : 0xFF4B2488;
    if (_disc(x, y, 15.5, 9.5, 4.6)) {
      return y > 10 && y.isOdd ? 0xFFF2766B : 0xFFFFD66B;
    }
    return const [
      0xFF3B1F8C,
      0xFF6A2FA6,
      0xFFA8409E,
      0xFFE2607F,
      0xFFF98E6A,
    ][((y + (x + y) % 2) ~/ 4).clamp(0, 4)];
  }

  static int _space(int x, int y) {
    if (y >= 3 &&
        y < 12 &&
        (y ~/ 3).isOdd != (x ~/ 4).isEven &&
        x > 2 &&
        x < 21) {
      final a = x % 4, b = y % 3;
      if (b == 1 && a != 3 ||
          a == 1 && b == 0 ||
          b == 2 && a.isEven && a != 3) {
        return const [0xFF5CF2A0, 0xFFFF6BB5, 0xFFFFC83D][(y ~/ 3 - 1) % 3];
      }
    }
    final d = (x - 12).abs();
    if (y >= 18 && y < 22 && d <= y - 18) return 0xFFF4F4FF;
    if (x == 12 && (y == 14 || y == 15)) return 0xFF5CE8FF;
    return pixelNoise(x, y) > 0.95 ? 0xFF8C8CE0 : 0xFF0A0A26;
  }

  static int _castle(int x, int y) {
    final tower = (x >= 3 && x < 8 || x >= 16 && x < 21) && y >= 8;
    final merlon =
        y == 7 && (x == 3 || x == 5 || x == 7 || x == 16 || x == 18 || x == 20);
    final wall = y >= 13 || y == 12 && x.isEven && x > 7 && x < 16;
    if (y >= 21) return (x + y).isEven ? 0xFF1E5C4A : 0xFF17463C;
    if (tower || merlon || wall) {
      if ((x == 5 || x == 18) && (y == 11 || y == 12)) return 0xFFFFD66B;
      if (_disc(x, y, 11.5, 18, 2.6) || x > 9 && x < 14 && y > 17) {
        return 0xFF2B1B12;
      }
      return (x + y * 2) % 5 == 0 ? 0xFF5E6488 : 0xFF777FA6;
    }
    if (_disc(x, y, 12, 5, 3)) return 0xFFF6F0C8;
    return pixelNoise(x, y) > 0.94
        ? 0xFFDCE4FF
        : (y > 8 ? 0xFF27386E : 0xFF1A2450);
  }

  static int _road(int x, int y) {
    final half = (y - 9) * 0.82 + 1.5;
    final d = (x - 11.5).abs();
    if (y < 10) {
      if (_disc(x, y, 5, 5, 2.6)) return 0xFFFFE27A;
      return y > 7 && (x * 7 % 5) > 1
          ? 0xFF2F9E6E
          : (y > 4 ? 0xFF8FDCFF : 0xFF5CB8FF);
    }
    if (y >= 17 && y < 22 && d < 4) {
      if (y == 17 && d > 2.6) return 0xFF4A4E5C;
      if (y == 18 && d < 2.6) return 0xFF9FE8FF;
      if (y == 21) return d > 1.6 ? 0xFF14141C : 0xFFC41E2E;
      return y == 20 && d > 2.6 ? 0xFFFFD66B : 0xFFF03A48;
    }
    if (d < half) {
      if (d < 0.6 && (y ~/ 2).isEven) return 0xFFFFFFFF;
      return d > half - 1.1
          ? ((y ~/ 2).isEven ? 0xFFFFFFFF : 0xFFE24A4A)
          : 0xFF4A4E5C;
    }
    return (y ~/ 2).isEven ? 0xFF3FBF5E : 0xFF35A851;
  }

  static int _sea(int x, int y) {
    final fx = (x - 12) / 5.2, fy = (y - 11) / 3.4;
    if (fx * fx + fy * fy < 1) {
      if (x == 15 && y == 10) return 0xFF14141C;
      return x == 12 || x == 9 ? 0xFFFFFFFF : 0xFFFF8A3D;
    }
    if (x >= 3 && x < 8 && (y - 11).abs() <= 7 - x + 1 && x < 7) {
      return 0xFFFF6A2B;
    }
    if (y > 20) return (x + y).isEven ? 0xFFE8CE8A : 0xFFD9B96C;
    if ((x == 2 || x == 20 || x == 22) && y > 14 - x % 3) {
      return y.isEven ? 0xFF2FC27A : 0xFF1F9A66;
    }
    if (_disc(x, y, 19, 6, 1.6) || x == 17 && y == 3) return 0xFFD8F6FF;
    return const [
      0xFF3FB9F2,
      0xFF2C97DE,
      0xFF2377C6,
      0xFF1C5AA8,
    ][((y + (x + y) % 2) ~/ 6).clamp(0, 3)];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _n;
    final sheet = PixelSheet();
    for (var y = 0; y < _n; y++) {
      for (var x = 0; x < _n; x++) {
        final color = switch (scene) {
          0 => _sunset(x, y),
          1 => _space(x, y),
          2 => _castle(x, y),
          3 => _road(x, y),
          _ => _sea(x, y),
        };
        sheet.put(Color(color), x * cell, y * cell, cell, cell);
      }
    }
    sheet.draw(canvas);
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene;
}
